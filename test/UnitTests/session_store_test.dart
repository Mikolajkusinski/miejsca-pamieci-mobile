import 'package:flutter_test/flutter_test.dart';
import 'package:memo_places_mobile/Objects/user.dart';
import 'package:memo_places_mobile/services/session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class InMemorySecureStore implements SecureKeyValueStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late InMemorySecureStore secure;
  late SessionStore store;

  final user = User(id: 7, username: 'tester', email: 'tester@example.com');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    secure = InMemorySecureStore();
    store = SessionStore(secure);
  });

  group('SessionStore', () {
    test('load returns null when nothing is stored', () async {
      expect(await store.load(), isNull);
    });

    test('save then load round-trips the user', () async {
      await store.save(Session(user: user));
      final loaded = await store.load();

      expect(loaded?.user.id, 7);
      expect(loaded?.user.email, 'tester@example.com');
    });

    test('clear removes the session', () async {
      await store.save(Session(user: user));
      await store.clear();
      expect(await store.load(), isNull);
      expect(secure.values, isEmpty);
    });

    test('tokens stored by earlier versions are deleted', () async {
      SharedPreferences.setMockInitialValues(
          {SessionStore.legacyUserPrefsKey: '{"token": "t"}'});
      for (final key in SessionStore.oldTokenKeys) {
        secure.values[key] = 'token';
      }

      expect(await store.load(), isNull);

      expect(secure.values, isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(SessionStore.legacyUserPrefsKey), isFalse);
    });
  });
}
