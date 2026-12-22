import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:memo_places_mobile/Objects/user.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Who is signed in on this device. Tokens are not here: Amplify keeps and
/// refreshes its own copy in secure storage.
class Session {
  final User user;

  const Session({required this.user});
}

/// Narrow secure-storage seam so tests can substitute an in-memory map.
abstract class SecureKeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureKeyValueStore implements SecureKeyValueStore {
  static const _storage = FlutterSecureStorage();

  const FlutterSecureKeyValueStore();

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class SessionStore {
  static const _userKey = 'session.user';

  /// Tokens stored by earlier versions; deleted on first load.
  static const oldTokenKeys = ['session.access', 'session.refresh'];

  /// The oldest version kept the user and token in plain preferences.
  static const legacyUserPrefsKey = 'user';

  final SecureKeyValueStore _secure;

  const SessionStore([this._secure = const FlutterSecureKeyValueStore()]);

  Future<Session?> load() async {
    await _deleteOldTokens();
    final userJson = await _secure.read(_userKey);
    if (userJson == null) return null;
    return Session(
        user: User.fromJson(jsonDecode(userJson) as Map<String, dynamic>));
  }

  Future<void> save(Session session) =>
      _secure.write(_userKey, jsonEncode(session.user.toJson()));

  Future<void> clear() => _secure.delete(_userKey);

  Future<void> _deleteOldTokens() async {
    for (final key in oldTokenKeys) {
      if (await _secure.read(key) != null) await _secure.delete(key);
    }
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(legacyUserPrefsKey)) {
      await prefs.remove(legacyUserPrefsKey);
    }
  }
}
