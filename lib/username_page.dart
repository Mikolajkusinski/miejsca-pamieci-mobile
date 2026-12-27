import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/services/account_repository.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/shared/app_page.dart';
import 'package:memo_places_mobile/shared/busy_overlay.dart';
import 'package:memo_places_mobile/shared/nickname.dart';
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
  late final _controller = TextEditingController(
    // Without a nickname the server gives a stand-in, "user #5".
    text: isNickname(widget.username) ? widget.username : '',
  );

  /// Why the server refused the name.
  String? _refused;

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
      late final String saved;
      await runWithBusyOverlay(context, () async {
        saved = (await account.rename(username)).username;
      });
      showSuccessToast(LocaleKeys.changes_succes_sent.tr());
      if (mounted) Navigator.pop(context, saved.isEmpty ? username : saved);
    } on ApiException catch (error) {
      final refused = switch (error.statusCode) {
        409 => LocaleKeys.nickname_taken.tr(),
        400 => LocaleKeys.nickname_refused.tr(),
        _ => null,
      };
      if (refused == null) {
        showErrorToast(error.message);
      } else if (mounted) {
        setState(() => _refused = refused);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AppPage.scroll(
    title: LocaleKeys.username.tr(),
    action: FilledButton(onPressed: _save, child: Text(LocaleKeys.save.tr())),
    children: [
      Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          maxLength: maxNickname,
          smartQuotesType: SmartQuotesType.disabled,
          forceErrorText: _refused,
          onChanged: (_) {
            if (_refused != null) setState(() => _refused = null);
          },
          decoration: InputDecoration(
            labelText: LocaleKeys.username.tr(),
            helperText: LocaleKeys.nickname_hint.tr(),
            helperMaxLines: 3,
            errorMaxLines: 3,
            counterText: '',
          ),
          validator: validateNickname,
          onFieldSubmitted: (_) => _save(),
        ),
      ),
    ],
  );
}
