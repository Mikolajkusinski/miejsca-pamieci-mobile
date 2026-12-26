import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/Objects/user.dart';
import 'package:memo_places_mobile/map/map_shell.dart';
import 'package:memo_places_mobile/offline_page.dart';
import 'package:memo_places_mobile/offline_place_adding_page.dart';
import 'package:memo_places_mobile/services/data_service.dart';

class _StartupState {
  final bool online;
  final bool welcomeSeen;
  final User? user;

  const _StartupState(
      {required this.online, required this.welcomeSeen, required this.user});
}

/// Startup router: decides between the offline pages, the welcome page and
/// the main shell from ONE future — no late fields racing the build.
class InternetChecker extends StatefulWidget {
  const InternetChecker({super.key});

  @override
  State<InternetChecker> createState() => _InternetCheckerState();
}

class _InternetCheckerState extends State<InternetChecker> {
  late final Future<_StartupState> _startup = _loadStartupState();

  Future<_StartupState> _loadStartupState() async {
    final welcomeSeen = await loadBoolLocalData('welcomePageDisplayed');
    final user = await loadUserData();
    final connectivity = await Connectivity().checkConnectivity();

    // Ethernet and VPN count as online too.
    const onlineKinds = {
      ConnectivityResult.wifi,
      ConnectivityResult.mobile,
      ConnectivityResult.ethernet,
      ConnectivityResult.vpn,
    };

    return _StartupState(
      online: connectivity.any(onlineKinds.contains),
      welcomeSeen: welcomeSeen ?? false,
      user: user,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_StartupState>(
      future: _startup,
      builder: (context, snapshot) {
        final state = snapshot.data;
        if (state == null) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        if (!state.online) {
          final user = state.user;
          return user != null
              ? OfflinePlaceAddingPage(owner: user.email)
              : const OfflinePage();
        }
        return MapShell(showWelcome: !state.welcomeSeen);
      },
    );
  }
}

/// Name of routes the user comes back to after signing in from them.
const keptAfterSignIn = 'kept-after-sign-in';

/// Goes back to where the user was asked to sign in, or starts over when that
/// was on the map.
void continueSignedIn(BuildContext context) {
  final navigator = Navigator.of(context);
  var kept = false;
  navigator.popUntil((route) {
    kept = route.settings.name == keptAfterSignIn;
    return kept || route.isFirst;
  });
  if (!kept) openAppFromStart(navigator.context);
}

/// Starts over after signing in or out. The old map has to go: left under the
/// new one it would keep the only position stream, and a recording would lose
/// its background mode.
void openAppFromStart(BuildContext context) => Navigator.pushAndRemoveUntil(
  context,
  MaterialPageRoute<void>(builder: (_) => const InternetChecker()),
  (_) => false,
);
