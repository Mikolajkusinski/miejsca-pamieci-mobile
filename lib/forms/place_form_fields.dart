import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/Objects/category.dart';
import 'package:memo_places_mobile/Objects/remote_image.dart';
import 'package:memo_places_mobile/forms/photos_field.dart';
import 'package:memo_places_mobile/services/catalog_repository.dart';
import 'package:memo_places_mobile/shared/app_page.dart';
import 'package:memo_places_mobile/shared/length_limit.dart';
import 'package:memo_places_mobile/shared/safe_url.dart';
import 'package:memo_places_mobile/theme/app_theme.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// Category lookups a form needs, already sorted by display order.
class FormCatalogs {
  final List<Category> types;
  final List<Category> sortofs;
  final List<Category> periods;

  FormCatalogs({
    required List<Category> types,
    required List<Category> periods,
    List<Category> sortofs = const [],
  }) : types = _sorted(types),
       sortofs = _sorted(sortofs),
       periods = _sorted(periods);

  // A copy: the given list can be shared or unmodifiable.
  static List<Category> _sorted(List<Category> items) =>
      [...items]..sort((a, b) => a.order.compareTo(b.order));

  static Future<FormCatalogs> fromRepository(CatalogRepository catalog,
      {bool withSortofs = true}) async {
    return FormCatalogs(
      types: await catalog.getTypes(),
      sortofs: withSortofs ? await catalog.getSortofs() : const [],
      periods: await catalog.getPeriods(),
    );
  }
}

/// Values collected by [PlaceFormFields]; owned by the screen so submit
/// handlers can read them and edit screens can prefill them.
class PlaceFormData {
  final nameController = TextEditingController();
  final descriptionController = TextEditingController();
  final wikiLinkController = TextEditingController();
  final topicLinkController = TextEditingController();
  int? typeId;
  int? sortofId;
  int? periodId;

  /// Photos on the server, and those of them to delete on save.
  final List<RemoteImage> storedImages = [];
  final List<RemoteImage> removedImages = [];

  /// Photos picked now, still to be sent.
  final List<File> images = [];

  bool get photosChanged => removedImages.isNotEmpty || images.isNotEmpty;

  /// A change already reached the server, though a later step failed.
  bool changeSent = false;

  String get name => nameController.text.trim();
  String get description => descriptionController.text.trim();
  String? get wikiLinkOrNull {
    final link = wikiLinkController.text.trim();
    return link.isEmpty ? null : link;
  }

  String? get topicLinkOrNull {
    final link = topicLinkController.text.trim();
    return link.isEmpty ? null : link;
  }

  void prefill({
    required String name,
    required String description,
    String wikiLink = '',
    String topicLink = '',
    int? typeId,
    int? sortofId,
    int? periodId,
    List<RemoteImage> images = const [],
  }) {
    nameController.text = name;
    descriptionController.text = description;
    wikiLinkController.text = wikiLink;
    topicLinkController.text = topicLink;
    this.typeId = typeId;
    this.sortofId = sortofId;
    this.periodId = periodId;
    storedImages
      ..clear()
      ..addAll(images);
  }

  void dispose() {
    nameController.dispose();
    descriptionController.dispose();
    wikiLinkController.dispose();
    topicLinkController.dispose();
  }
}

/// The one form body shared by every place and trail form, in the web app's
/// sections. Wrap it in a `Form`; the save button belongs to the screen.
class PlaceFormFields extends StatefulWidget {
  /// Backend limits.
  static const maxName = 100;
  static const maxDescription = 10000;
  static const maxLink = 512;

  final PlaceFormData data;
  final Future<FormCatalogs> Function() loadCatalogs;

  /// Where the place or trail is.
  final String positionTitle;
  final Widget position;
  final bool showSortof;
  final bool showLinks;

  const PlaceFormFields({
    super.key,
    required this.data,
    required this.loadCatalogs,
    required this.positionTitle,
    required this.position,
    this.showSortof = true,
    this.showLinks = true,
  });

  @override
  State<PlaceFormFields> createState() => _PlaceFormFieldsState();
}

class _PlaceFormFieldsState extends State<PlaceFormFields> {
  late Future<FormCatalogs> _catalogs = widget.loadCatalogs();

  String? _required(Object? value) =>
      value == null || (value is String && value.trim().isEmpty)
      ? LocaleKeys.field_required.tr()
      : null;

  /// Links are optional, but a filled-in link must be a plain http(s) URL.
  String? _linkValidator(String? value) {
    final link = value?.trim() ?? '';
    if (link.isEmpty) return null;
    return parseSafeHttpUrl(link) == null ? LocaleKeys.invalid_link.tr() : null;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<FormCatalogs>(
      future: _catalogs,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return LoadError(
            error: snapshot.error,
            onRetry: () => setState(() {
              _catalogs = widget.loadCatalogs();
            }),
          );
        }
        final catalogs = snapshot.data;
        if (catalogs == null) {
          return const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return _fields(catalogs);
      },
    );
  }

  Widget _withTip(Widget field, String tip) => Row(
    children: [
      Expanded(child: field),
      Tooltip(
        message: tip,
        triggerMode: TooltipTriggerMode.tap,
        showDuration: const Duration(seconds: 8),
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.all(12),
        child: SizedBox.square(
          dimension: minTarget,
          child: Icon(
            Icons.info_outline,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    ],
  );

  Widget _category({
    required String label,
    required String tip,
    required List<Category> options,
    required int? value,
    required ValueChanged<int?> onChanged,
  }) {
    final language = Localizations.localeOf(context).languageCode;
    return _withTip(
      DropdownButtonFormField<int>(
        isExpanded: true,
        style: Theme.of(context).textTheme.bodyLarge,
        icon: const Icon(Icons.expand_more),
        // A category deleted in the panel meanwhile must be chosen again.
        initialValue: options.any((option) => option.id == value)
            ? value
            : null,
        decoration: InputDecoration(
          labelText: label,
          hintText: LocaleKeys.choose.tr(),
          floatingLabelBehavior: FloatingLabelBehavior.always,
        ),
        validator: _required,
        onChanged: onChanged,
        items: [
          for (final option in options)
            DropdownMenuItem(
              value: option.id,
              child: Text(
                option.label(language),
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
      tip,
    );
  }

  Widget _section(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleMedium!.copyWith(fontSize: 15),
          ),
        ),
        for (final child in children) ...[const SizedBox(height: 12), child],
      ],
    ),
  );

  Widget _fields(FormCatalogs catalogs) {
    final data = widget.data;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _section(LocaleKeys.section_basic.tr(), [
          TextFormField(
            controller: data.nameController,
            maxLength: PlaceFormFields.maxName,
            inputFormatters: const [LengthLimit(PlaceFormFields.maxName)],
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: LocaleKeys.name.tr(),
              counterText: '',
            ),
            validator: _required,
          ),
        ]),
        _section(widget.positionTitle, [widget.position]),
        _section(LocaleKeys.section_details.tr(), [
          _category(
            label: LocaleKeys.filter_type.tr(),
            tip: LocaleKeys.type_tip.tr(),
            options: catalogs.types,
            value: data.typeId,
            onChanged: (value) => data.typeId = value,
          ),
          if (widget.showSortof)
            _category(
              label: LocaleKeys.filter_sortof.tr(),
              tip: LocaleKeys.sortof_tip.tr(),
              options: catalogs.sortofs,
              value: data.sortofId,
              onChanged: (value) => data.sortofId = value,
            ),
          _category(
            label: LocaleKeys.filter_period.tr(),
            tip: LocaleKeys.period_tip.tr(),
            options: catalogs.periods,
            value: data.periodId,
            onChanged: (value) => data.periodId = value,
          ),
          TextFormField(
            controller: data.descriptionController,
            maxLength: PlaceFormFields.maxDescription,
            inputFormatters: const [
              LengthLimit(PlaceFormFields.maxDescription),
            ],
            buildCounter: lengthCounter(data.descriptionController),
            minLines: 4,
            maxLines: 12,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: LocaleKeys.description.tr(),
              alignLabelWithHint: true,
            ),
            validator: _required,
          ),
        ]),
        if (widget.showLinks)
          _section(LocaleKeys.section_sources.tr(), [
            TextFormField(
              controller: data.wikiLinkController,
              keyboardType: TextInputType.url,
              autocorrect: false,
              maxLength: PlaceFormFields.maxLink,
              decoration: InputDecoration(
                labelText: LocaleKeys.wiki_link.tr(),
                counterText: '',
              ),
              validator: _linkValidator,
            ),
            _withTip(
              TextFormField(
                controller: data.topicLinkController,
                keyboardType: TextInputType.url,
                autocorrect: false,
                maxLength: PlaceFormFields.maxLink,
                decoration: InputDecoration(
                  counterText: '',
                  labelText: LocaleKeys.topic_link.tr(),
                ),
                validator: _linkValidator,
              ),
              LocaleKeys.topic_link_tip.tr(),
            ),
          ]),
        _section(LocaleKeys.section_photos.tr(), [
          PhotosField(
            stored: data.storedImages,
            added: data.images,
            onRemoveStored: (image) {
              data.storedImages.remove(image);
              data.removedImages.add(image);
            },
          ),
        ]),
      ],
    );
  }
}
