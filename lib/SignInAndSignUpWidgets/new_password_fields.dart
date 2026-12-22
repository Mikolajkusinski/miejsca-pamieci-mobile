import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/SignInAndSignUpWidgets/hide_password.dart';
import 'package:memo_places_mobile/SignInAndSignUpWidgets/password_rules_checklist.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// New password with a live rule checklist, plus the repeat field. Used by
/// sign-up and password reset; must sit inside a [Form].
class NewPasswordFields extends StatefulWidget {
  final TextEditingController controller;

  const NewPasswordFields({super.key, required this.controller});

  @override
  State<NewPasswordFields> createState() => _NewPasswordFieldsState();
}

class _NewPasswordFieldsState extends State<NewPasswordFields> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: widget.controller,
          obscureText: _hidden,
          autofillHints: const [AutofillHints.newPassword],
          decoration: InputDecoration(
            labelText: LocaleKeys.enter_pass.tr(),
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: HidePassword(
              isPasswordHidden: _hidden,
              onHiddenChange: () => setState(() => _hidden = !_hidden),
            ),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return LocaleKeys.field_required.tr();
            }
            // The checklist below spells out which rule fails.
            return PasswordRules(value).allMet ? null : '';
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: ValueListenableBuilder(
            valueListenable: widget.controller,
            builder: (context, value, _) =>
                PasswordRulesChecklist(password: value.text),
          ),
        ),
        const SizedBox(height: 16),
        TextFormField(
          obscureText: _hidden,
          autofillHints: const [AutofillHints.newPassword],
          decoration: InputDecoration(
            labelText: LocaleKeys.confirm_pass.tr(),
            prefixIcon: const Icon(Icons.lock_outline),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return LocaleKeys.field_required.tr();
            }
            return value == widget.controller.text
                ? null
                : LocaleKeys.same_password.tr();
          },
        ),
      ],
    );
  }
}
