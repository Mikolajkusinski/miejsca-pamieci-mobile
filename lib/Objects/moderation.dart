import 'package:easy_localization/easy_localization.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

enum ModerationStatus { verified, pending, rejected }

/// Where a place or trail stands with the moderators.
class Moderation {
  final ModerationStatus status;

  /// A reason code from the backend (`no_sources`, `duplicate`, ...).
  final String? rejectionReason;

  /// The moderator's own words for the author.
  final String? rejectionComment;

  const Moderation(this.status, {this.rejectionReason, this.rejectionComment});

  /// Reads the moderation fields shared by all place and path DTOs.
  factory Moderation.fromJson(Map<String, dynamic> json) {
    if (json['verified'] as bool? ?? false) {
      return const Moderation(ModerationStatus.verified);
    }
    if (json['rejectedAt'] == null) {
      return const Moderation(ModerationStatus.pending);
    }
    return Moderation(
      ModerationStatus.rejected,
      rejectionReason: json['rejectionReason'] as String?,
      rejectionComment: json['rejectionComment'] as String?,
    );
  }

  bool get isVerified => status == ModerationStatus.verified;
  bool get isRejected => status == ModerationStatus.rejected;

  String get statusLabel => switch (status) {
    ModerationStatus.verified => LocaleKeys.status_verified.tr(),
    ModerationStatus.pending => LocaleKeys.status_pending.tr(),
    ModerationStatus.rejected => LocaleKeys.status_rejected.tr(),
  };

  /// Codes this app version doesn't know read as "other reason".
  String get reasonLabel => switch (rejectionReason) {
    'no_sources' => LocaleKeys.rejection_no_sources.tr(),
    'duplicate' => LocaleKeys.rejection_duplicate.tr(),
    'insufficient_description' =>
      LocaleKeys.rejection_insufficient_description.tr(),
    'wrong_location' => LocaleKeys.rejection_wrong_location.tr(),
    _ => LocaleKeys.rejection_other.tr(),
  };
}
