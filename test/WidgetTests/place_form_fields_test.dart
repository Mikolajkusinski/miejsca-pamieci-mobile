import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memo_places_mobile/Objects/category.dart';
import 'package:memo_places_mobile/Objects/remote_image.dart';
import 'package:memo_places_mobile/forms/memory_form_page.dart';
import 'package:memo_places_mobile/forms/photos_field.dart';
import 'package:memo_places_mobile/forms/place_form_fields.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

FormCatalogs _catalogs() => FormCatalogs(
      types: [const Category(id: 1, name: 't', order: 1)],
      sortofs: [const Category(id: 1, name: 's', order: 1)],
      periods: [const Category(id: 1, name: 'p', order: 1)],
    );

Widget _wrap(Widget child) => MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: Form(child: child))),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('failed catalog load shows retry, then renders the fields',
      (tester) async {
    var calls = 0;
    final data = PlaceFormData();
    await tester.pumpWidget(_wrap(PlaceFormFields(
      positionTitle: 'where',
      position: const SizedBox(),
      data: data,
      loadCatalogs: () async {
        calls++;
        if (calls == 1) throw const ApiException('backend down');
        return _catalogs();
      },
    )));
    await tester.pumpAndSettle();

    expect(find.text('backend down'), findsOneWidget);
    await tester.tap(find.text(LocaleKeys.refresh));
    await tester.pumpAndSettle();

    expect(find.text(LocaleKeys.name), findsOneWidget);
    expect(find.text(LocaleKeys.filter_type), findsOneWidget);
    expect(find.text(LocaleKeys.filter_sortof), findsOneWidget);
    expect(find.text(LocaleKeys.filter_period), findsOneWidget);
    expect(find.text(LocaleKeys.description), findsOneWidget);
    // Empty image grid renders the add tile.
    expect(find.byIcon(Icons.add_a_photo), findsOneWidget);
    data.dispose();
  });

  testWidgets('trail variant hides the sortof dropdown and links stay',
      (tester) async {
    final data = PlaceFormData();
    await tester.pumpWidget(_wrap(PlaceFormFields(
      positionTitle: 'where',
      position: const SizedBox(),
      data: data,
      showSortof: false,
      loadCatalogs: () async => _catalogs(),
    )));
    await tester.pumpAndSettle();

    expect(find.text(LocaleKeys.filter_sortof), findsNothing);
    expect(find.text(LocaleKeys.wiki_link), findsOneWidget);
    data.dispose();
  });

  testWidgets('link fields reject non-http(s) schemes and accept https',
      (tester) async {
    final data = PlaceFormData();
    final formKey = GlobalKey<FormState>();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: PlaceFormFields(
              positionTitle: 'where',
              position: const SizedBox(),
              data: data,
              loadCatalogs: () async => _catalogs(),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    data.wikiLinkController.text = 'javascript:alert(1)';
    data.topicLinkController.text = 'https://example.com/topic';
    formKey.currentState!.validate();
    await tester.pump();

    expect(find.text(LocaleKeys.invalid_link), findsOneWidget);

    data.wikiLinkController.text = 'https://pl.wikipedia.org/wiki/Palmiry';
    formKey.currentState!.validate();
    await tester.pump();

    expect(find.text(LocaleKeys.invalid_link), findsNothing);
    data.dispose();
  });

  testWidgets('photos can be removed, which frees room for new ones', (
    tester,
  ) async {
    const url = 'https://example.com/photo.jpg';
    final data = PlaceFormData()
      ..prefill(
        name: 'n',
        description: 'd',
        images: const [
          RemoteImage(id: 1, url: url),
          RemoteImage(id: 2, url: url),
          RemoteImage(id: 3, url: url),
        ],
      );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PhotosField(
            stored: data.storedImages,
            added: data.images,
            onRemoveStored: (image) {
              data.storedImages.remove(image);
              data.removedImages.add(image);
            },
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.add_a_photo), findsNothing);

    await tester.tap(find.byTooltip(LocaleKeys.remove_photo).at(1));
    await tester.pump();
    expect(find.byIcon(Icons.add_a_photo), findsOneWidget);
    expect(data.removedImages.single.id, 2);
    data.dispose();
  });

  test('categories of a trail load without the kinds of place', () async {
    final catalogs = FormCatalogs(
      types: const [
        Category(id: 1, name: 'b', order: 2),
        Category(id: 2, name: 'a', order: 1),
      ],
      periods: const [],
    );
    expect(catalogs.types.map((type) => type.id), [2, 1]);
    expect(catalogs.sortofs, isEmpty);
  });

  test('a failed photo is the only one sent again', () async {
    final data = PlaceFormData()
      ..removedImages.add(const RemoteImage(id: 9, url: ''))
      ..images.addAll([File('1.jpg'), File('2.jpg')]);
    final sent = <String>[];
    var broken = true;
    Future<void> send() => sendPhotos(
      data,
      delete: (id) async => sent.add('delete $id'),
      upload: (image) async {
        final name = image.path;
        if (name == '2.jpg' && broken) throw const ApiException('offline');
        sent.add(name);
        return RemoteImage(id: sent.length, url: name);
      },
    );
    await expectLater(send(), throwsA(isA<ApiException>()));
    // The sent one still takes one of the three places.
    expect(data.storedImages.map((image) => image.url), ['1.jpg']);
    expect(data.images.single.path, '2.jpg');
    broken = false;
    await send();
    expect(sent, ['delete 9', '1.jpg', '2.jpg']);
    expect(data.storedImages, hasLength(2));
    data.dispose();
  });

  test('a photo that is already deleted does not block the new ones', () async {
    final data = PlaceFormData()
      ..removedImages.add(const RemoteImage(id: 9, url: ''))
      ..images.add(File('1.jpg'));
    await sendPhotos(
      data,
      delete: (_) async => throw const ApiException('not found', 404),
      upload: (image) async => RemoteImage(id: 1, url: image.path),
    );
    expect(data.photosChanged, isFalse);
    expect(data.storedImages.single.id, 1);
    data.dispose();
  });
}
