import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memo_places_mobile/Objects/user.dart';
import 'package:memo_places_mobile/confirm_sign_up_page.dart';
import 'package:memo_places_mobile/forgot_password_page.dart';
import 'package:memo_places_mobile/reset_password_page.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/auth_service.dart';
import 'package:memo_places_mobile/services/session_store.dart';
import 'package:memo_places_mobile/sign_in.dart';
import 'package:memo_places_mobile/sign_up.dart';
import 'package:memo_places_mobile/totp_page.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

/// Records calls; the account starts unconfirmed.
class FakeAuthService implements AuthService {
  final List<String> calls = [];
  bool confirmed = false;
  bool twoStep = false;

  @override
  bool get isConfigured => true;

  @override
  Future<void> signUp(
          {required String email,
          required String username,
          required String password}) async =>
      calls.add('signUp $email');

  @override
  Future<void> confirmSignUp(
      {required String email, required String code}) async {
    calls.add('confirm $email $code');
    if (code != '123456') throw const ApiException('wrong code');
    confirmed = true;
  }

  @override
  Future<void> resendSignUpCode(String email) async =>
      calls.add('resend $email');

  @override
  Future<Session> signIn(String email, String password) async {
    calls.add('signIn $email');
    if (!confirmed) throw const AccountNotConfirmedException('confirm first');
    if (twoStep) throw const TotpRequiredException('code');
    return Session(user: User(id: 0, username: 'a', email: email));
  }

  @override
  Future<Session> confirmTotp(String code) async {
    calls.add('totp $code');
    if (code == '000000') throw const ApiException('too late', 401);
    if (code != '123456') throw const ApiException('wrong code');
    return const Session(user: User(id: 0, username: 'a', email: 'a@b.pl'));
  }

  @override
  Future<void> resetPassword(String email) async => calls.add('reset $email');

  @override
  Future<void> confirmResetPassword(
          {required String email,
          required String newPassword,
          required String code}) async =>
      calls.add('newPassword $email $newPassword $code');

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeAuthService auth;

  setUp(() {
    auth = FakeAuthService();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('PonnamKarthik/fluttertoast'),
            (_) async => true);
  });

  Future<void> open(WidgetTester tester, Widget page) => tester.pumpWidget(
        Provider<AuthService>.value(
            value: auth, child: MaterialApp(home: page)),
      );

  Future<void> submit(WidgetTester tester) async {
    final button = find.byType(FilledButton);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('sign-up leads to the code screen', (tester) async {
    await open(tester, SignUp(togglePages: () {}));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Ala');
    await tester.enterText(fields.at(1), 'ala@example.com');
    // No symbol: the Cognito pool doesn't ask for one.
    await tester.enterText(fields.at(2), 'Password1');
    await tester.enterText(fields.at(3), 'Password1');
    await submit(tester);

    expect(auth.calls, ['signUp ala@example.com']);
    expect(find.byType(ConfirmSignUpPage), findsOneWidget);
  });

  testWidgets('signing in to an unconfirmed account sends a new code',
      (tester) async {
    await open(tester, SignIn(togglePages: () {}));
    await tester.enterText(find.byType(TextField).at(0), 'ala@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'Password1');
    await submit(tester);

    expect(find.byType(ConfirmSignUpPage), findsOneWidget);
    expect(auth.calls, ['signIn ala@example.com', 'resend ala@example.com']);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('an account with two-step verification asks for a code',
      (tester) async {
    auth
      ..confirmed = true
      ..twoStep = true;
    await open(tester, SignIn(togglePages: () {}));
    await tester.enterText(find.byType(TextField).at(0), 'ala@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'Password1');
    await submit(tester);
    expect(find.byType(TotpPage), findsOneWidget);

    await tester.enterText(find.byType(TextField), '999999');
    await submit(tester);
    expect(find.byType(TotpPage), findsOneWidget);

    // Cognito no longer waits for the code: back to the password.
    await tester.enterText(find.byType(TextField), '000000');
    await submit(tester);
    expect(find.byType(TotpPage), findsNothing);
    expect(find.byType(SignIn), findsOneWidget);
    expect(auth.calls, ['signIn ala@example.com', 'totp 999999', 'totp 000000']);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('an e-mail address is no public nickname', (tester) async {
    await open(tester, SignUp(togglePages: () {}));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'ala@example.com');
    await tester.enterText(fields.at(1), 'ala@example.com');
    await tester.enterText(fields.at(2), 'Password1');
    await tester.enterText(fields.at(3), 'Password1');
    await submit(tester);
    expect(auth.calls, isEmpty);
    expect(find.text(LocaleKeys.nickname_rules), findsOneWidget);
  });

  testWidgets('a wrong code keeps the screen open', (tester) async {
    await open(tester,
        const ConfirmSignUpPage(email: 'ala@example.com', password: 'x'));
    await tester.enterText(find.byType(TextField), '12a34');
    await submit(tester);
    expect(auth.calls, isEmpty, reason: 'an incomplete code is not sent');

    await tester.enterText(find.byType(TextField), '999999');
    await submit(tester);
    expect(auth.calls, ['confirm ala@example.com 999999']);
    expect(find.byType(ConfirmSignUpPage), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('password reset asks for the code and the new password',
      (tester) async {
    await open(tester, const ForgotPasswordPage());
    await tester.enterText(find.byType(TextField), 'ala@example.com');
    await submit(tester);
    expect(find.byType(ResetPasswordPage), findsOneWidget);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '123456');
    await tester.enterText(fields.at(1), 'Password1');
    await tester.enterText(fields.at(2), 'Password1');
    await submit(tester);

    expect(auth.calls, [
      'reset ala@example.com',
      'newPassword ala@example.com Password1 123456',
    ]);
    await tester.pump(const Duration(seconds: 2));
  });
}
