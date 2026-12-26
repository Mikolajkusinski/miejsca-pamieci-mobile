import 'package:flutter/material.dart';
import 'package:memo_places_mobile/internet_checker.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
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

/// Who reads a forum screen. Guests can read everything; writing and liking
/// asks them to sign in.
mixin ForumMember<T extends StatefulWidget> on State<T> {
  Session? _session;
  bool _sessionLoaded = false;

  int? get userId => _session?.user.id;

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
    setState(() {
      _session = session;
      _sessionLoaded = true;
    });
  }

  /// Called when a guest has signed in: what is on the screen was loaded
  /// without their likes.
  void onSignedIn() {}

  Future<void> signIn() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const SignInOrSingUpPage()),
    );
    if (!mounted) return;
    await loadSession();
    if (mounted && _session != null) onSignedIn();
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
