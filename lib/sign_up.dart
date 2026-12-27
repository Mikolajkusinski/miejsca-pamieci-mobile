import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/SignInAndSignUpWidgets/auth_header.dart';
import 'package:memo_places_mobile/SignInAndSignUpWidgets/google_auth_button.dart';
import 'package:memo_places_mobile/SignInAndSignUpWidgets/new_password_fields.dart';
import 'package:memo_places_mobile/SignInAndSignUpWidgets/sign_in_sign_up_switch_button.dart';
import 'package:memo_places_mobile/confirm_sign_up_page.dart';
import 'package:memo_places_mobile/config/app_config.dart';
import 'package:memo_places_mobile/internet_checker.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/auth_service.dart';
import 'package:memo_places_mobile/shared/busy_overlay.dart';
import 'package:memo_places_mobile/shared/nickname.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

class SignUp extends StatefulWidget {
  final void Function() togglePages;

  const SignUp({super.key, required this.togglePages});

  @override
  State<SignUp> createState() => _SignUpState();
}

class _SignUpState extends State<SignUp> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  static final _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  @override
  void dispose() {
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    if (!_formKey.currentState!.validate()) return;
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;
    final username = _usernameController.text.trim();
    final auth = context.read<AuthService>();

    try {
      await runWithBusyOverlay(
        context,
        () => auth.signUp(email: email, username: username, password: password),
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) =>
              ConfirmSignUpPage(email: email, password: password),
        ),
      );
    } on ApiException catch (error) {
      showErrorToast(error.message);
    }
  }

  Future<void> _signUpWithGoogle() async {
    final auth = context.read<AuthService>();
    try {
      await runWithBusyOverlay(context, auth.signInWithGoogle);
      if (!mounted) return;
      continueSignedIn(context);
      showSuccessToast(LocaleKeys.succes_signed_in.tr());
    } on ApiException catch (error) {
      showErrorToast(error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(LocaleKeys.sign_up.tr())),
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
                      TextFormField(
                        controller: _usernameController,
                        autofillHints: const [AutofillHints.nickname],
                        maxLength: maxNickname,
                        smartQuotesType: SmartQuotesType.disabled,
                        decoration: InputDecoration(
                          labelText: LocaleKeys.username.tr(),
                          helperText: LocaleKeys.nickname_hint.tr(),
                          helperMaxLines: 3,
                          errorMaxLines: 3,
                          counterText: '',
                          prefixIcon: const Icon(Icons.account_circle_outlined),
                        ),
                        validator: validateNickname,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        decoration: InputDecoration(
                          labelText: LocaleKeys.enter_email.tr(),
                          prefixIcon: const Icon(Icons.email_outlined),
                        ),
                        validator: (value) {
                          final email = value?.trim() ?? '';
                          if (email.isEmpty) {
                            return LocaleKeys.field_required.tr();
                          }
                          if (!_emailRegex.hasMatch(email)) {
                            return LocaleKeys.invalid_email.tr();
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      NewPasswordFields(controller: _passwordController),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _signUp,
                        child: Text(LocaleKeys.sign_up.tr()),
                      ),
                      if (AppConfig.isFederationConfigured) ...[
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            const Expanded(child: Divider()),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Text(
                                LocaleKeys.or.tr(),
                                style: Theme.of(context).textTheme.bodyMedium!
                                    .copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ),
                            const Expanded(child: Divider()),
                          ],
                        ),
                        const SizedBox(height: 24),
                        GoogleAuthButton(onPressed: _signUpWithGoogle),
                      ],
                      const SizedBox(height: 32),
                      SignInSignUpSwitchButton(
                        isAccountCreated: false,
                        loginRegisterSwitch: widget.togglePages,
                      ),
                      const SizedBox(height: 16),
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
