import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:memo_places_mobile/services/account_repository.dart';
import 'package:memo_places_mobile/services/api_client.dart';
import 'package:memo_places_mobile/services/auth_service.dart';

class StubAuthService implements AuthService {
  @override
  Future<String?> currentIdToken() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Future<Account> _me(String body) => AccountRepository(
  ApiClient(
    StubAuthService(),
    inner: MockClient((_) async => http.Response(body, 200)),
    addBreadcrumb: (_) {},
  ),
).me();

void main() {
  test('the name is the public one, never the generated username', () async {
    final account = await _me(
      '{"id": 7, "username": "3f2a-uuid", "displayName": "Jan Kowalski"}',
    );
    expect(account.id, 7);
    expect(account.username, 'Jan Kowalski');
    expect((await _me('{"id": 7, "username": "3f2a-uuid"}')).username, '');
  });
}
