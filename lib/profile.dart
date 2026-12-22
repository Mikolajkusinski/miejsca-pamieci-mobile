import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/Objects/user.dart';
import 'package:memo_places_mobile/internet_checker.dart';
import 'package:memo_places_mobile/map/map_selection.dart';
import 'package:memo_places_mobile/my_objects.dart';
import 'package:memo_places_mobile/pending_uploads_page.dart';
import 'package:memo_places_mobile/reset_password_page.dart';
import 'package:memo_places_mobile/services/account_repository.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/auth_service.dart';
import 'package:memo_places_mobile/services/offline_queue.dart';
import 'package:memo_places_mobile/services/places_repository.dart';
import 'package:memo_places_mobile/services/session_store.dart';
import 'package:memo_places_mobile/services/trails_repository.dart';
import 'package:memo_places_mobile/shared/app_page.dart';
import 'package:memo_places_mobile/shared/busy_overlay.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:memo_places_mobile/username_page.dart';
import 'package:provider/provider.dart';

/// The signed-in user's account. Closes with a [MapSelection] when the user
/// picked one of their entries to see on the map.
class Profile extends StatefulWidget {
  final User user;

  const Profile(this.user, {super.key});

  @override
  State<Profile> createState() => _ProfileState();
}

class _ProfileState extends State<Profile> {
  late User _user = widget.user;

  /// Numbers beside the rows; they appear when known.
  int _rejected = 0;
  int _waiting = 0;

  @override
  void initState() {
    super.initState();
    _count();
  }

  Future<void> _count() async {
    final account = context.read<AccountRepository>();
    final places = context.read<PlacesRepository>();
    final trails = context.read<TrailsRepository>();
    final queued = await const OfflineQueue().load();
    if (!mounted) return;
    setState(() {
      _waiting = queued.where((p) => p.belongsTo(_user.email)).length;
    });
    try {
      final me = await account.me();
      final moderations = [
        for (final place in await places.getByUser(me.id)) place.moderation,
        for (final trail in await trails.getByUser(me.id)) trail.moderation,
      ];
      if (!mounted) return;
      setState(() {
        _rejected = moderations.where((m) => m.isRejected).length;
      });
    } on ApiException {
      // Only the number is missing; the list itself shows what went wrong.
    }
  }

  Future<T?> _open<T>(Widget page) =>
      Navigator.push<T>(context, MaterialPageRoute(builder: (_) => page));

  Future<void> _openObjects() async {
    final selection = await _open<MapSelection>(const MyObjects());
    if (!mounted) return;
    if (selection != null) {
      Navigator.pop(context, selection);
    } else {
      _count();
    }
  }

  Future<void> _openWaiting() async {
    await _open<void>(PendingUploadsPage(owner: _user.email));
    if (mounted) _count();
  }

  Future<void> _rename() async {
    final store = context.read<SessionStore>();
    final username = await _open<String>(UsernamePage(_user.username));
    if (username == null) return;
    final user = User(id: _user.id, username: username, email: _user.email);
    await store.save(Session(user: user));
    if (mounted) setState(() => _user = user);
  }

  Future<void> _changePassword() async {
    final auth = context.read<AuthService>();
    final send = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(LocaleKeys.change_pass.tr()),
        content: Text(
          LocaleKeys.password_code_info.tr(namedArgs: {'email': _user.email}),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(LocaleKeys.cancel.tr()),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(LocaleKeys.send_code.tr()),
          ),
        ],
      ),
    );
    if (send != true || !mounted) return;
    try {
      await runWithBusyOverlay(context, () => auth.resetPassword(_user.email));
      if (mounted) _open<void>(ResetPasswordPage(email: _user.email));
    } on ApiException catch (error) {
      showErrorToast(error.message);
    }
  }

  Future<void> _signOut() async {
    // Clears Amplify credentials and the stored session.
    await context.read<AuthService>().signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute<void>(builder: (_) => const InternetChecker()),
      (route) => false,
    );
  }

  Widget _header() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: scheme.tertiary,
            foregroundColor: scheme.onTertiary,
            child: Text(
              _user.username.isEmpty ? '?' : _user.username[0].toUpperCase(),
              style: theme.textTheme.titleLarge!.copyWith(
                color: scheme.onTertiary,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_user.username, style: theme.textTheme.titleMedium),
                Text(
                  _user.email,
                  style: theme.textTheme.bodyMedium!.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    String? subtitle,
    int count = 0,
  }) {
    final terra = TerraColors.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (count > 0)
            Badge(
              label: Text('$count'),
              largeSize: 24,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              backgroundColor: terra.warning,
              textColor: terra.onWarning,
              textStyle: Theme.of(context).textTheme.labelMedium,
            ),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_right),
        ],
      ),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return AppPage.scroll(
      title: LocaleKeys.account.tr(),
      children: [
        _header(),
        const SizedBox(height: 14),
        _row(
          icon: Icons.place_outlined,
          title: LocaleKeys.my_objects.tr(),
          subtitle: _rejected == 0
              ? null
              : LocaleKeys.to_fix.tr(namedArgs: {'count': '$_rejected'}),
          count: _rejected,
          onTap: _openObjects,
        ),
        _row(
          icon: Icons.cloud_upload_outlined,
          title: LocaleKeys.pending_uploads.tr(),
          subtitle: LocaleKeys.pending_info.tr(),
          count: _waiting,
          onTap: _openWaiting,
        ),
        const Divider(),
        _row(
          icon: Icons.edit_outlined,
          title: LocaleKeys.username.tr(),
          subtitle: _user.username,
          onTap: _rename,
        ),
        _row(
          icon: Icons.lock_outlined,
          title: LocaleKeys.change_pass.tr(),
          subtitle: LocaleKeys.password_code_row.tr(),
          onTap: _changePassword,
        ),
        const Divider(),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: Icon(Icons.logout, color: error),
          title: Text(
            LocaleKeys.sign_out.tr(),
            style: TextStyle(color: error),
          ),
          onTap: _signOut,
        ),
      ],
    );
  }
}
