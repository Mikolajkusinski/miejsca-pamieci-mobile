import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/offlineWidgets/offline_places_list.dart';
import 'package:memo_places_mobile/services/offline_sync_service.dart';
import 'package:memo_places_mobile/shared/busy_overlay.dart';
import 'package:memo_places_mobile/shared/sync_toast.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

/// Places saved offline that aren't fully on the server yet, with the reason
/// when the server refused one.
class PendingUploadsPage extends StatefulWidget {
  final String owner;

  const PendingUploadsPage({super.key, required this.owner});

  @override
  State<PendingUploadsPage> createState() => _PendingUploadsPageState();
}

class _PendingUploadsPageState extends State<PendingUploadsPage> {
  int _version = 0;

  Future<void> _sendNow() async {
    final sync = context.read<OfflineSyncService>();
    final report = await runWithBusyOverlay(
        context, () => sync.syncPlaces(widget.owner, retryRejected: true));
    showSyncToast(report);
    if (mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(LocaleKeys.pending_uploads.tr())),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: OfflinePlacesList(
                  key: ValueKey(_version), owner: widget.owner),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                onPressed: _sendNow,
                child: Text(LocaleKeys.send_now.tr()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
