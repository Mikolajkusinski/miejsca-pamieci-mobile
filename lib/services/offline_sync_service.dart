import 'package:memo_places_mobile/Objects/offline_place.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/log.dart';
import 'package:memo_places_mobile/services/offline_queue.dart';
import 'package:memo_places_mobile/services/places_repository.dart';

class SyncReport {
  /// Sent completely, photos included.
  final int succeeded;

  /// Will be tried again: no connection, server trouble, expired session.
  final int waiting;

  /// Refused by the server; the user has to act.
  final int rejected;

  const SyncReport({this.succeeded = 0, this.waiting = 0, this.rejected = 0});

  int get total => succeeded + waiting + rejected;
}

/// Sends places saved while offline. An entry leaves the queue only when the
/// place and all its photos are on the server. Progress is stored after every
/// step, so an interrupted run never creates the same place twice.
class OfflineSyncService {
  final PlacesRepository _places;
  final OfflineQueue _queue;

  Future<SyncReport>? _running;

  OfflineSyncService(this._places, [this._queue = const OfflineQueue()]);

  /// Sends what [owner] added. Entries the server refused before are skipped
  /// unless [retryRejected]. Calls made during a run share its result.
  Future<SyncReport> syncPlaces(String owner, {bool retryRejected = false}) =>
      _running ??= _sync(
        owner,
        retryRejected,
      ).whenComplete(() => _running = null);

  Future<SyncReport> _sync(String owner, bool retryRejected) async {
    var succeeded = 0, waiting = 0, rejected = 0;
    var stopped = false;
    for (final place in await _queue.load()) {
      if (!place.belongsTo(owner)) continue;
      if (place.error != null && !retryRejected) continue;
      if (stopped) {
        waiting++;
        continue;
      }

      var current = place.copyWith(error: () => null);
      try {
        await _send(current, (next) async {
          current = next;
          await _queue.replace(next);
        });
        await _queue.remove(current);
        succeeded++;
      } on ApiException catch (error) {
        if (_isFinal(error)) {
          await _queue.replace(current.copyWith(error: () => error.message));
          rejected++;
        } else {
          waiting++;
          // The others would be refused too.
          stopped = error.isLimit;
        }
      }
    }
    return SyncReport(
      succeeded: succeeded,
      waiting: waiting,
      rejected: rejected,
    );
  }

  Future<void> _send(
    OfflinePlace place,
    Future<void> Function(OfflinePlace) saveProgress,
  ) async {
    var current = place;
    var remoteId = current.remoteId;
    if (remoteId == null) {
      remoteId = await _places.create(
        PlaceDraft(
          placeName: current.placeName,
          description: current.description,
          lng: current.lng,
          lat: current.lat,
          typeId: current.type,
          sortofId: current.sortof,
          periodId: current.period,
        ),
      );
      current = current.copyWith(remoteId: remoteId);
      await saveProgress(current);
    }

    for (final name in current.images) {
      final file = await _queue.imageFile(name);
      if (await file.exists()) {
        await _places.uploadImage(remoteId, file);
      } else {
        logError('Offline photo is missing: $name', name: 'sync');
      }
      current = current.copyWith(
        images: [
          for (final other in current.images)
            if (other != name) other,
        ],
      );
      await saveProgress(current);
      await _queue.deleteImage(name);
    }
  }

  /// Sending the same request again can't succeed. Sign-in problems, timeouts
  /// and limits can pass, so those are retried.
  static bool _isFinal(ApiException error) {
    final status = error.statusCode;
    return !error.isLimit &&
        status != null &&
        status >= 400 &&
        status < 500 &&
        !const {401, 403, 408}.contains(status);
  }
}
