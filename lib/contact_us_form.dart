import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/contact_repository.dart';
import 'package:memo_places_mobile/services/data_service.dart';
import 'package:memo_places_mobile/shared/app_page.dart';
import 'package:memo_places_mobile/shared/busy_overlay.dart';
import 'package:memo_places_mobile/shared/length_limit.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

class ContactUsForm extends StatefulWidget {
  const ContactUsForm({super.key});

  @override
  State<ContactUsForm> createState() => _ContactUsFormState();
}

class _ContactUsFormState extends State<ContactUsForm> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();

  /// Plain addresses only, as in the backend.
  static final _emailRegex = RegExp(
    r"^[\p{L}\p{N}._+'\-]+@(?:[\p{L}\p{N}\-]+\.)+[\p{L}\p{N}\-]{2,}$",
    unicode: true,
  );

  @override
  void initState() {
    super.initState();
    _fillEmail();
  }

  Future<void> _fillEmail() async {
    final user = await loadUserData();
    if (user == null || !mounted || _emailController.text.isNotEmpty) return;
    _emailController.text = user.email;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _titleController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    if (!_formKey.currentState!.validate()) return;
    final contact = context.read<ContactRepository>();

    try {
      await runWithBusyOverlay(
        context,
        () => contact.send(
          email: _emailController.text.trim().toLowerCase(),
          title: _titleController.text.trim(),
          description: _messageController.text.trim(),
        ),
      );
      if (!mounted) return;
      showSuccessToast(LocaleKeys.message_sent_succes.tr());
      Navigator.pop(context);
    } on ApiException catch (error) {
      showErrorToast(error.message);
    }
  }

  String? _required(String? value) => (value == null || value.trim().isEmpty)
      ? LocaleKeys.field_required.tr()
      : null;

  String? _validateEmail(String? value) =>
      _required(value) ??
      (_emailRegex.hasMatch(value!.trim())
          ? null
          : LocaleKeys.invalid_email.tr());

  @override
  Widget build(BuildContext context) => AppPage.scroll(
    title: LocaleKeys.contact_us.tr(),
    action: FilledButton(
      onPressed: _sendMessage,
      child: Text(LocaleKeys.send.tr()),
    ),
    children: [
      Form(
        key: _formKey,
        child: Column(
          spacing: 14,
          children: [
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              maxLength: 254,
              decoration: InputDecoration(
                labelText: LocaleKeys.your_email.tr(),
                counterText: '',
              ),
              validator: _validateEmail,
            ),
            TextFormField(
              controller: _titleController,
              maxLength: 64,
              inputFormatters: const [LengthLimit(64)],
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: LocaleKeys.title.tr(),
                counterText: '',
              ),
              validator: _required,
            ),
            TextFormField(
              controller: _messageController,
              minLines: 4,
              maxLines: 10,
              maxLength: 360,
              inputFormatters: const [LengthLimit(360)],
              buildCounter: lengthCounter(_messageController),
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: LocaleKeys.message.tr(),
                alignLabelWithHint: true,
              ),
              validator: _required,
            ),
          ],
        ),
      ),
    ],
  );
}
