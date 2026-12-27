import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// A six-digit code: from Cognito's e-mail unless [label] says otherwise.
class CodeField extends StatelessWidget {
  static const length = 6;

  final TextEditingController controller;
  final String? label;

  const CodeField({super.key, required this.controller, this.label});

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(length),
      ],
      decoration: InputDecoration(
        labelText: label ?? LocaleKeys.enter_code.tr(),
        prefixIcon: const Icon(Icons.pin_outlined),
      ),
      validator: (value) => value?.length == length
          ? null
          : LocaleKeys.code_incomplete.tr(),
    );
  }
}
