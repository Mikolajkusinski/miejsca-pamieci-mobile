import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/Objects/forum.dart';
import 'package:memo_places_mobile/forum/forum_member.dart';
import 'package:memo_places_mobile/services/forum_repository.dart';
import 'package:memo_places_mobile/shared/app_page.dart';
import 'package:memo_places_mobile/shared/length_limit.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

/// Starts a thread about a place, or edits [thread]. Pops with true when it
/// was saved.
class ThreadForm extends StatefulWidget {
  final int? placeId;
  final String placeName;
  final ForumThread? thread;

  const ThreadForm({
    super.key,
    required int this.placeId,
    required this.placeName,
  }) : thread = null;

  const ThreadForm.edit({
    super.key,
    required ForumThread this.thread,
    required this.placeName,
  }) : placeId = null;

  @override
  State<ThreadForm> createState() => _ThreadFormState();
}

class _ThreadFormState extends State<ThreadForm> with ForumMember<ThreadForm> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.thread?.title);
  late final _content = TextEditingController(text: widget.thread?.content);

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    // The sign-in can end while the user is writing. The text stays.
    if (isGuest) {
      await signIn();
      if (!mounted || isGuest) return;
    }
    final forum = context.read<ForumRepository>();
    final title = _title.text.trim();
    final content = _content.text.trim();
    final thread = widget.thread;
    final saved = await attempt(
      () => thread == null
          ? forum.addThread(widget.placeId!, title, content)
          : forum.updateThread(thread.id, title, content),
      blocking: true,
    );
    if (!saved || !mounted) return;
    showSuccessToast(
      thread == null
          ? LocaleKeys.thread_published.tr()
          : LocaleKeys.thread_saved.tr(),
    );
    Navigator.pop(context, true);
  }

  String? _required(String? value) => (value == null || value.trim().isEmpty)
      ? LocaleKeys.field_required.tr()
      : null;

  @override
  Widget build(BuildContext context) => AppPage.scroll(
    title: widget.thread == null
        ? LocaleKeys.new_thread.tr()
        : LocaleKeys.edit_thread.tr(),
    action: FilledButton(
      onPressed: _save,
      child: Text(
        widget.thread == null ? LocaleKeys.publish.tr() : LocaleKeys.save.tr(),
      ),
    ),
    children: [
      Text(
        LocaleKeys.thread_about.tr(namedArgs: {'place': widget.placeName}),
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: 14),
      Form(
        key: _formKey,
        child: Column(
          spacing: 14,
          children: [
            TextFormField(
              controller: _title,
              maxLength: ForumRepository.maxTitle,
              inputFormatters: const [LengthLimit(ForumRepository.maxTitle)],
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: LocaleKeys.title.tr(),
                counterText: '',
              ),
              validator: _required,
            ),
            TextFormField(
              controller: _content,
              minLines: 7,
              maxLines: null,
              maxLength: ForumRepository.maxContent,
              inputFormatters: const [LengthLimit(ForumRepository.maxContent)],
              buildCounter:
                  (
                    context, {
                    required currentLength,
                    required isFocused,
                    required maxLength,
                  }) => Text(
                    '${_content.text.length} / $maxLength',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: LocaleKeys.thread_content.tr(),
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
