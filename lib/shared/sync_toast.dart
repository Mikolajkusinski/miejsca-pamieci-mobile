import 'package:easy_localization/easy_localization.dart';
import 'package:memo_places_mobile/services/offline_sync_service.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// Tells the user how sending offline places went; silent when there was
/// nothing to send.
void showSyncToast(SyncReport report) {
  if (report.total == 0) return;
  if (report.rejected > 0) {
    showErrorToast(LocaleKeys.sync_rejected.tr());
  } else if (report.waiting > 0) {
    showErrorToast(LocaleKeys.sync_result.tr(namedArgs: {
      'ok': '${report.succeeded}',
      'failed': '${report.waiting}',
    }));
  } else {
    showSuccessToast(LocaleKeys.stored_places_upload_succes.tr());
  }
}
