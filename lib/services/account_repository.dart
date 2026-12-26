import 'package:memo_places_mobile/services/api_client.dart';

/// The signed-in user as the backend knows them.
class Account {
  /// The id places and trails refer to; Cognito sessions don't know it.
  final int id;

  /// The name others see; empty when the server didn't send it.
  final String username;

  const Account({required this.id, required this.username});
}

class AccountRepository {
  /// Backend limit and allowed characters.
  static const maxUsername = 150;
  static final usernamePattern = RegExp(r'^[\p{L}\p{N}_\s.\-]+$', unicode: true);

  final ApiClient _api;

  const AccountRepository(this._api);

  Future<Account> me() async =>
      _parse(await _api.get('/api/v1/users/me') as Map<String, dynamic>);

  Future<void> rename(String username) =>
      _api.patch('/api/v1/users/me', body: {'username': username});

  static Account _parse(Map<String, dynamic> json) => Account(
    id: (json['id'] as num).toInt(),
    // Not `username`: until the user changes it, that is a generated id.
    username: json['displayName'] as String? ?? '',
  );
}
