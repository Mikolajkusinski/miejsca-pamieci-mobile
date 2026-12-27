import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:memo_places_mobile/services/account_repository.dart';
import 'package:memo_places_mobile/services/api_client.dart';
import 'package:memo_places_mobile/services/auth_service.dart';
import 'package:memo_places_mobile/shared/nickname.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:memo_places_mobile/username_page.dart';
import 'package:provider/provider.dart';

class StubAuthService implements AuthService {
  @override
  Future<String?> currentIdToken() async => 't';

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  test('nicknames follow the rules of the server', () {
    for (final name in ["O'Neil", 'Анна-Мария', 'Jan_K. 2', 'e\u0301va']) {
      expect(isNickname(name), isTrue, reason: name);
    }
    for (final name in ['a@b.pl', 'user #5', '...', '', 'a\nb']) {
      expect(isNickname(name), isFalse, reason: name);
    }
  });

  testWidgets('says why the server refused the name', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('PonnamKarthik/fluttertoast'),
          (_) async => true,
        );
    var status = 409;
    String? saved;
    final api = ApiClient(
      StubAuthService(),
      inner: MockClient(
        (_) async =>
            http.Response(jsonEncode({'id': 5, 'displayName': 'Anna'}), status),
      ),
      addBreadcrumb: (_) {},
    );
    await tester.pumpWidget(
      Provider(
        create: (_) => AccountRepository(api),
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => saved = await Navigator.push<String>(
                context,
                MaterialPageRoute(
                  builder: (_) => const UsernamePage('user #5'),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // The stand-in of an account without a nickname can't be saved.
    expect(find.text('user #5'), findsNothing);

    Future<void> save(String name) async {
      await tester.enterText(find.byType(TextField), name);
      await tester.pump();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
    }

    await save('Anna');
    expect(find.text(LocaleKeys.nickname_taken), findsOneWidget);
    status = 400;
    await save('Admin');
    expect(find.text(LocaleKeys.nickname_refused), findsOneWidget);
    status = 200;
    await save('anna');
    expect(saved, 'Anna', reason: 'the name as the server shows it');
    await tester.pump(const Duration(seconds: 2));
  });
}
