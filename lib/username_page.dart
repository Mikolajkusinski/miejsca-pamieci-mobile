import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/services/account_repository.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/shared/app_page.dart';
import 'package:memo_places_mobile/shared/busy_overlay.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

/// Changes the name others see. Closes with the new name.
class UsernamePage extends StatefulWidget {
  final String username;

  const UsernamePage(this.username, {super.key});

  @override
  State<UsernamePage> createState() => _UsernamePageState();
}

class _UsernamePageState extends State<UsernamePage> {
  final _formKey = GlobalKey<FormState>();
  late final _controller = TextEditingController(text: widget.username);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final account = context.read<AccountRepository>();
    final username = _controller.text.trim();
    try {
      await runWithBusyOverlay(context, () => account.rename(username));
      showSuccessToast(LocaleKeys.changes_succes_sent.tr());
      if (mounted) Navigator.pop(context, username);
    } on ApiException catch (error) {
      showErrorToast(error.message);
    }
  }

  String? _validate(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return LocaleKeys.field_required.tr();
    if (!AccountRepository.usernamePattern.hasMatch(name)) {
      return LocaleKeys.username_rules.tr();
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => AppPage.scroll(
    title: LocaleKeys.username.tr(),
    action: FilledButton(
      onPressed: _save,
      child: Text(LocaleKeys.save.tr()),
    ),
    children: [
      Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          maxLength: AccountRepository.maxUsername,
          decoration: InputDecoration(
            labelText: LocaleKeys.username.tr(),
            errorMaxLines: 3,
            counterText: '',
          ),
          validator: _validate,
          onFieldSubmitted: (_) => _save(),
        ),
      ),
    ],
  );
}
