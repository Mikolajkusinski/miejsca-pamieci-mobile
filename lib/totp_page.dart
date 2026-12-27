import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/SignInAndSignUpWidgets/auth_header.dart';
import 'package:memo_places_mobile/SignInAndSignUpWidgets/code_field.dart';
import 'package:memo_places_mobile/internet_checker.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/auth_service.dart';
import 'package:memo_places_mobile/shared/busy_overlay.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

/// Second step of signing in, for accounts with two-step verification: the
/// code from an authenticator app.
class TotpPage extends StatefulWidget {
  const TotpPage({super.key});

  @override
  State<TotpPage> createState() => _TotpPageState();
}

class _TotpPageState extends State<TotpPage> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthService>();
    try {
      await runWithBusyOverlay(
        context,
        () => auth.confirmTotp(_codeController.text),
      );
      if (!mounted) return;
      continueSignedIn(context);
      showSuccessToast(LocaleKeys.succes_signed_in.tr());
    } on ApiException catch (error) {
      showErrorToast(error.message);
      if (!mounted) return;
      _codeController.clear();
      // The password has to be entered again.
      if (error.statusCode == 401) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(LocaleKeys.totp_title.tr())),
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
                      LocaleKeys.totp_info.tr(),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 24),
                    CodeField(
                      controller: _codeController,
                      label: LocaleKeys.totp_code.tr(),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _confirm,
                      child: Text(LocaleKeys.confirm.tr()),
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
