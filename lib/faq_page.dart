import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/shared/app_page.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

class FaqPage extends StatelessWidget {
  const FaqPage({super.key});

  static const _entries = [
    (LocaleKeys.faq1_q, LocaleKeys.faq1_a),
    (LocaleKeys.faq2_q, LocaleKeys.faq2_a),
    (LocaleKeys.faq3_q, LocaleKeys.faq3_a),
    (LocaleKeys.faq4_q, LocaleKeys.faq4_a),
    (LocaleKeys.faq5_q, LocaleKeys.faq5_a),
    (LocaleKeys.faq6_q, LocaleKeys.faq6_a),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppPage.scroll(
      title: LocaleKeys.faq.tr(),
      children: [
        for (final (question, answer) in _entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              padding: EdgeInsets.zero,
              child: ExpansionTile(
                shape: const Border(),
                iconColor: theme.colorScheme.onSurface,
                collapsedIconColor: theme.colorScheme.onSurface,
                textColor: theme.colorScheme.onSurface,
                tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                title: Text(
                  question.tr(),
                  style: theme.textTheme.titleSmall!.copyWith(fontSize: 15),
                ),
                children: [
                  Text(
                    answer.tr(),
                    style: theme.textTheme.bodyMedium!.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
