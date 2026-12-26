import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/Objects/user.dart';
import 'package:memo_places_mobile/internet_checker.dart';
import 'package:memo_places_mobile/services/account_repository.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/forum_repository.dart';
import 'package:memo_places_mobile/services/session_store.dart';
import 'package:memo_places_mobile/shared/busy_overlay.dart';
import 'package:memo_places_mobile/sign_in_or_sign_up_page.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:provider/provider.dart';

/// A forum screen: signing in from it, or from a screen above it, leads back
/// to it.
Route<T> forumRoute<T>(Widget page) => MaterialPageRoute<T>(
  settings: const RouteSettings(name: keptAfterSignIn),
  builder: (_) => page,
);

/// A list that follows changes made on the screens above it, also those that
/// the server confirms only when the user is back.
mixin FollowsForum<T extends StatefulWidget> on State<T> {
  late final ValueListenable<int> _changes = context
      .read<ForumRepository>()
      .changes;
  int _seen = 0;

  void onForumChanged();

  @override
  void initState() {
    super.initState();
    _seen = _changes.value;
    _changes.addListener(_onChange);
  }

  @override
  void dispose() {
    _changes.removeListener(_onChange);
    super.dispose();
  }

  /// Below another screen it waits for [catchUp].
  void _onChange() {
    if (ModalRoute.of(context)?.isCurrent ?? true) catchUp();
  }

  /// Called when the user comes back.
  void catchUp() {
    if (_seen == _changes.value) return;
    _seen = _changes.value;
    onForumChanged();
  }
}

/// Who reads a forum screen. Guests can read everything; writing and liking
/// asks them to sign in.
mixin ForumMember<T extends StatefulWidget> on State<T> {
  /// Signing in stores this: only the backend knows the id.
  static const _unknownId = 0;

  Session? _session;
  bool _sessionLoaded = false;

  /// Null for guests, and until the server has told it.
  int? get userId => switch (_session?.user.id) {
    null || _unknownId => null,
    final id => id,
  };

  /// False also while it isn't known yet.
  bool get isGuest => _sessionLoaded && _session == null;

  @override
  void initState() {
    super.initState();
    loadSession();
  }

  Future<void> loadSession() async {
    final session = await context.read<SessionStore>().load();
    if (!mounted) return;
    final wasGuest = isGuest;
    setState(() {
      _session = session;
      _sessionLoaded = true;
    });
    if (session == null) return;
    if (wasGuest) onSignedIn();
    if (session.user.id == _unknownId) _loadUserId(session.user.email);
  }

  /// Until it is known the user can't change what they wrote.
  Future<void> _loadUserId(String email) async {
    final store = context.read<SessionStore>();
    try {
      final account = await context.read<AccountRepository>().me();
      // Signed out while the server was answering: don't bring the user back.
      final user = (await store.load())?.user;
      if (user == null || user.email != email) return;
      final known = Session(
        user: User(id: account.id, username: user.username, email: email),
      );
      await store.save(known);
      if (mounted) setState(() => _session = known);
    } on ApiException catch (error) {
      // The sign-in has ended.
      if (error.statusCode == 401 && mounted) setState(() => _session = null);
    }
  }

  /// Called when a guest has signed in, here or on a screen above: what is on
  /// this one was loaded without their likes.
  void onSignedIn() {}

  Future<void> signIn() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const SignInOrSingUpPage()),
    );
    if (mounted) await loadSession();
  }

  /// Runs [action] and tells why it failed. Returns true when it didn't.
  Future<bool> attempt(
    Future<void> Function() action, {
    bool blocking = false,
  }) async {
    try {
      await (blocking ? runWithBusyOverlay(context, action) : action());
      return true;
    } on ApiException catch (error) {
      showErrorToast(error.message);
      // The sign-in has ended.
      if (error.statusCode == 401 && mounted) await loadSession();
      return false;
    }
  }
}
