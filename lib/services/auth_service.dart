import 'package:amplify_auth_cognito/amplify_auth_cognito.dart';
import 'package:amplify_flutter/amplify_flutter.dart' hide ApiException;
import 'package:easy_localization/easy_localization.dart';
import 'package:memo_places_mobile/Objects/user.dart';
import 'package:memo_places_mobile/config/amplify_config.dart';
import 'package:memo_places_mobile/config/app_config.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/session_store.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// Auth boundary for the app. Screens depend on this interface; tests stub it.
abstract class AuthService {
  /// False until real Cognito ids are supplied via dart-define — the app then
  /// runs in anonymous, map-browsing-only mode.
  bool get isConfigured;

  /// Throws [TotpRequiredException] when the account also takes a code from an
  /// authenticator app; [confirmTotp] then finishes signing in.
  Future<Session> signIn(String email, String password);
  Future<Session> confirmTotp(String code);
  Future<void> signUp(
      {required String email,
      required String username,
      required String password});
  Future<void> confirmSignUp({required String email, required String code});
  Future<Session> signInWithGoogle();
  Future<void> resetPassword(String email);
  Future<void> confirmResetPassword(
      {required String email,
      required String newPassword,
      required String code});

  /// Sends the sign-up code again.
  Future<void> resendSignUpCode(String email);

  /// Fresh ID token (Amplify refreshes automatically), or null when signed
  /// out / unconfigured. The backend checks the ID token's audience, so the
  /// access token would be refused.
  Future<String?> currentIdToken();

  Future<void> signOut();
}

class CognitoAuthService implements AuthService {
  final SessionStore _sessionStore;

  CognitoAuthService(this._sessionStore);

  @override
  bool get isConfigured => AppConfig.isAuthConfigured;

  /// Call once before runApp. A no-op when Cognito ids are absent.
  static Future<void> configure() async {
    if (!AppConfig.isAuthConfigured || Amplify.isConfigured) return;
    await Amplify.addPlugin(AmplifyAuthCognito());
    await Amplify.configure(buildAmplifyConfig());
  }

  @override
  Future<Session> signIn(String email, String password) async {
    _ensureConfigured();
    try {
      final result =
          await Amplify.Auth.signIn(username: email, password: password);
      if (!result.isSignedIn &&
          result.nextStep.signInStep == AuthSignInStep.done) {
        throw ApiException(LocaleKeys.bad_credentials.tr());
      }
      if (!result.isSignedIn) {
        if (result.nextStep.signInStep == AuthSignInStep.confirmSignUp) {
          throw AccountNotConfirmedException(
              LocaleKeys.account_not_confirmed.tr());
        }
        if (result.nextStep.signInStep ==
            AuthSignInStep.confirmSignInWithTotpMfaCode) {
          throw TotpRequiredException(LocaleKeys.totp_info.tr());
        }
        throw ApiException(LocaleKeys.alert_error.tr());
      }
      return await _buildAndPersistSession();
    } on ApiException {
      rethrow;
    } on Exception catch (e) {
      // A previous half-finished sign-in blocks new attempts — reset and retry.
      if (e.runtimeType.toString().contains('InvalidState')) {
        await Amplify.Auth.signOut();
        return signIn(email, password);
      }
      throw mapAuthError(e);
    }
  }

  @override
  Future<Session> confirmTotp(String code) async {
    _ensureConfigured();
    try {
      final result = await Amplify.Auth.confirmSignIn(confirmationValue: code);
      if (!result.isSignedIn) throw ApiException(LocaleKeys.alert_error.tr());
      return await _buildAndPersistSession();
    } on ApiException {
      rethrow;
    } on Exception catch (e) {
      // Cognito waits a few minutes for the code, and not for ever.
      if (e.runtimeType.toString().contains('NotAuthorized')) {
        throw ApiException(LocaleKeys.session_expired.tr(), 401);
      }
      throw mapAuthError(e);
    }
  }

  @override
  Future<void> signUp(
      {required String email,
      required String username,
      required String password}) async {
    _ensureConfigured();
    try {
      // Mirrors the web app: username is the email, display name in `name`.
      await Amplify.Auth.signUp(
        username: email,
        password: password,
        options: SignUpOptions(userAttributes: {
          AuthUserAttributeKey.email: email,
          AuthUserAttributeKey.name: username,
        }),
      );
    } on Exception catch (e) {
      // Nobody should learn here who has an account: the next screen reads the
      // same either way.
      if (e.runtimeType.toString().contains('UsernameExists')) return;
      throw mapAuthError(e);
    }
  }

  @override
  Future<void> confirmSignUp(
      {required String email, required String code}) async {
    _ensureConfigured();
    try {
      await Amplify.Auth.confirmSignUp(username: email, confirmationCode: code);
    } on Exception catch (e) {
      // Also an account that is confirmed already; see signUp.
      if (e.runtimeType.toString().contains('NotAuthorized')) {
        throw ApiException(LocaleKeys.code_invalid.tr());
      }
      throw mapAuthError(e);
    }
  }

  @override
  Future<void> resendSignUpCode(String email) async {
    _ensureConfigured();
    try {
      await Amplify.Auth.resendSignUpCode(username: email);
    } on Exception catch (e) {
      // Confirmed already; see signUp.
      if (e.runtimeType.toString().contains('InvalidParameter')) return;
      throw mapAuthError(e);
    }
  }

  @override
  Future<Session> signInWithGoogle() async {
    _ensureConfigured();
    if (!AppConfig.isFederationConfigured) {
      throw ApiException(LocaleKeys.alert_error.tr());
    }
    try {
      await Amplify.Auth.signInWithWebUI(provider: AuthProvider.google);
      return await _buildAndPersistSession();
    } on Exception catch (e) {
      throw mapAuthError(e);
    }
  }

  @override
  Future<void> resetPassword(String email) async {
    _ensureConfigured();
    try {
      await Amplify.Auth.resetPassword(username: email);
    } on Exception catch (e) {
      throw mapAuthError(e);
    }
  }

  @override
  Future<void> confirmResetPassword(
      {required String email,
      required String newPassword,
      required String code}) async {
    _ensureConfigured();
    try {
      await Amplify.Auth.confirmResetPassword(
        username: email,
        newPassword: newPassword,
        confirmationCode: code,
      );
    } on Exception catch (e) {
      throw mapAuthError(e);
    }
  }

  @override
  Future<String?> currentIdToken() async {
    if (!isConfigured) return null;
    try {
      final session = await Amplify.Auth.fetchAuthSession();
      if (!session.isSignedIn) return null;
      final tokens =
          (session as CognitoAuthSession).userPoolTokensResult.value;
      return tokens.idToken.raw;
    } on Exception catch (e) {
      // Without this a failed refresh would send the request unsigned, and
      // the 401 that follows would sign the user out.
      if (e.runtimeType.toString().contains('Network')) {
        throw ApiException(LocaleKeys.no_connection_error.tr());
      }
      return null;
    }
  }

  @override
  Future<void> signOut() async {
    if (isConfigured) {
      await Amplify.Auth.signOut();
    }
    await _sessionStore.clear();
  }

  Future<Session> _buildAndPersistSession() async {
    String email = '';
    String name = '';
    for (final attribute in await Amplify.Auth.fetchUserAttributes()) {
      if (attribute.userAttributeKey == AuthUserAttributeKey.email) {
        email = attribute.value;
      } else if (attribute.userAttributeKey == AuthUserAttributeKey.name) {
        name = attribute.value;
      }
    }

    final result = Session(
      // Backend user id comes from /users/me when needed; auth only knows
      // the Cognito identity.
      user: User(
        id: 0,
        username: name.isNotEmpty ? name : email,
        email: email,
      ),
    );
    await _sessionStore.save(result);
    return result;
  }

  void _ensureConfigured() {
    if (!isConfigured) {
      throw ApiException(LocaleKeys.alert_error.tr());
    }
  }
}

/// The account exists but its e-mail code was never entered; the UI answers
/// with the code screen.
class AccountNotConfirmedException extends ApiException {
  const AccountNotConfirmedException(super.message);
}

/// The password was right; the account also takes a code from an app.
class TotpRequiredException extends ApiException {
  const TotpRequiredException(super.message);
}

/// Maps Amplify exceptions to localized [ApiException]s. Matching is by type
/// name because the concrete Cognito exception classes are not all exported.
ApiException mapAuthError(Exception error) {
  final typeName = error.runtimeType.toString();
  if (typeName.contains('NotAuthorized') ||
      typeName.contains('UserNotFound')) {
    return ApiException(LocaleKeys.bad_credentials.tr());
  }
  if (typeName.contains('UserNotConfirmed')) {
    return AccountNotConfirmedException(LocaleKeys.account_not_confirmed.tr());
  }
  if (typeName.contains('CodeMismatch')) {
    return ApiException(LocaleKeys.code_invalid.tr());
  }
  if (typeName.contains('ExpiredCode')) {
    return ApiException(LocaleKeys.code_expired.tr());
  }
  if (typeName.contains('LimitExceeded') ||
      typeName.contains('TooManyRequests') ||
      typeName.contains('TooManyFailedAttempts')) {
    return ApiException(LocaleKeys.too_many_attempts.tr());
  }
  if (typeName.contains('Network')) {
    return ApiException(LocaleKeys.no_connection_error.tr());
  }
  return ApiException(LocaleKeys.alert_error.tr());
}
