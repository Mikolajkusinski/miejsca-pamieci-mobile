import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/services/forum_repository.dart';
import 'package:memo_places_mobile/shared/length_limit.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// Field for a reply, new or edited, with its send button.
class ReplyComposer extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool editing;
  final bool sending;
  final VoidCallback onSend;
  final VoidCallback onCancelEdit;

  const ReplyComposer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.editing,
    required this.sending,
    required this.onSend,
    required this.onCancelEdit,
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller, focusNode]),
    builder: (context, _) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (editing) _editBar(context),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: _field(context)),
            const SizedBox(width: 8),
            _button(context),
          ],
        ),
        if (editing || focusNode.hasFocus)
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 4),
            child: Text(
              '${controller.text.length}'
              ' / ${ForumRepository.maxReply}',
              style: Theme.of(context).textTheme.bodySmall!.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    ),
  );

  Widget _editBar(BuildContext context) => Row(
    children: [
      Icon(Icons.edit, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          LocaleKeys.edit_reply.tr(),
          style: Theme.of(context).textTheme.titleSmall,
        ),
      ),
      IconButton(
        tooltip: LocaleKeys.cancel.tr(),
        onPressed: sending ? null : onCancelEdit,
        icon: const Icon(Icons.close),
      ),
    ],
  );

  Widget _field(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(22),
      borderSide: BorderSide(color: color),
    );
    final outline = scheme.onSurface.withValues(alpha: 0.25);
    return TextField(
      controller: controller,
      focusNode: focusNode,
      readOnly: sending,
      minLines: 1,
      maxLines: 5,
      maxLength: ForumRepository.maxReply,
      inputFormatters: const [LengthLimit(ForumRepository.maxReply)],
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        hintText: LocaleKeys.write_reply.tr(),
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        counterText: '',
        isDense: true,
        fillColor: Theme.of(context).scaffoldBackgroundColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 11,
        ),
        border: border(outline),
        enabledBorder: border(outline),
        focusedBorder: border(scheme.primary),
      ),
    );
  }

  Widget _button(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (sending) {
      return const SizedBox.square(
        dimension: 44,
        child: Padding(
          padding: EdgeInsets.all(10),
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      );
    }
    return IconButton(
      style: IconButton.styleFrom(
        fixedSize: const Size.square(44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        disabledBackgroundColor: Colors.transparent,
        disabledForegroundColor: scheme.onSurfaceVariant.withValues(alpha: 0.5),
      ),
      tooltip: editing ? LocaleKeys.save.tr() : LocaleKeys.send.tr(),
      onPressed: controller.text.trim().isEmpty ? null : onSend,
      icon: Icon(editing ? Icons.check : Icons.send),
    );
  }
}
