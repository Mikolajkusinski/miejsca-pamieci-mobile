import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/SignInAndSignUpWidgets/auth_header.dart';
import 'package:memo_places_mobile/SignInAndSignUpWidgets/code_field.dart';
import 'package:memo_places_mobile/SignInAndSignUpWidgets/new_password_fields.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/auth_service.dart';
import 'package:memo_places_mobile/shared/busy_overlay.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

/// Second step of a password reset: the code from the e-mail and the new
/// password. Opened after the code was sent; closes itself when done.
class ResetPasswordPage extends StatefulWidget {
  final String email;

  const ResetPasswordPage({super.key, required this.email});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthService>();
    try {
      await runWithBusyOverlay(
        context,
        () => auth.confirmResetPassword(
          email: widget.email,
          newPassword: _passwordController.text,
          code: _codeController.text,
        ),
      );
      if (!mounted) return;
      showSuccessToast(LocaleKeys.password_changed.tr());
      Navigator.pop(context);
    } on ApiException catch (error) {
      showErrorToast(error.message);
    }
  }

  Future<void> _resend() async {
    final auth = context.read<AuthService>();
    try {
      await runWithBusyOverlay(context, () => auth.resetPassword(widget.email));
      showSuccessToast(LocaleKeys.code_sent.tr());
    } on ApiException catch (error) {
      showErrorToast(error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(LocaleKeys.restart_password.tr())),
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
                  autovalidateMode: AutovalidateMode.onUserInteraction,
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
                      const SizedBox(height: 16),
                      NewPasswordFields(controller: _passwordController),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _submit,
                        child: Text(LocaleKeys.change_pass.tr()),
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
