import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/SignInAndSignUpWidgets/auth_header.dart';
import 'package:memo_places_mobile/SignInAndSignUpWidgets/code_field.dart';
import 'package:memo_places_mobile/internet_checker.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/auth_service.dart';
import 'package:memo_places_mobile/shared/busy_overlay.dart';
import 'package:memo_places_mobile/sign_in_or_sign_up_page.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

/// Last step of sign-up: the code from the e-mail activates the account, then
/// the user is signed in with the password they have just typed.
class ConfirmSignUpPage extends StatefulWidget {
  final String email;
  final String password;

  /// Set when the user comes from a refused sign-in: their first code may
  /// have expired, so a new one goes out right away.
  final bool sendCodeOnOpen;

  const ConfirmSignUpPage({
    super.key,
    required this.email,
    required this.password,
    this.sendCodeOnOpen = false,
  });

  @override
  State<ConfirmSignUpPage> createState() => _ConfirmSignUpPageState();
}

class _ConfirmSignUpPageState extends State<ConfirmSignUpPage> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  bool _confirmed = false;

  @override
  void initState() {
    super.initState();
    if (widget.sendCodeOnOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _resend());
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _resend() async {
    final auth = context.read<AuthService>();
    try {
      await runWithBusyOverlay(
        context,
        () => auth.resendSignUpCode(widget.email),
      );
      showSuccessToast(LocaleKeys.code_sent.tr());
    } on ApiException catch (error) {
      showErrorToast(error.message);
    }
  }

  Future<void> _confirm() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthService>();
    try {
      await runWithBusyOverlay(context, () async {
        // The code works once: if only the sign-in failed, don't send it again.
        if (!_confirmed) {
          await auth.confirmSignUp(
            email: widget.email,
            code: _codeController.text,
          );
          _confirmed = true;
        }
        await auth.signIn(widget.email, widget.password);
      });
      if (!mounted) return;
      showSuccessToast(LocaleKeys.account_created_succes.tr());
      _replaceWith(const InternetChecker());
    } on ApiException catch (error) {
      showErrorToast(error.message);
      if (_confirmed && mounted) {
        _replaceWith(const SignInOrSingUpPage());
      }
    }
  }

  void _replaceWith(Widget page) => Navigator.pushReplacement(
    context,
    MaterialPageRoute(builder: (context) => page),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(LocaleKeys.confirm_account.tr())),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          child: Column(
            children: [
              const AuthHeader(),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        LocaleKeys.code_sent_to.tr(
                          namedArgs: {'email': widget.email},
                        ),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 24),
                      CodeField(controller: _codeController),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _confirm,
                        child: Text(LocaleKeys.confirm.tr()),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _resend,
                        child: Text(LocaleKeys.resend_code.tr()),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
