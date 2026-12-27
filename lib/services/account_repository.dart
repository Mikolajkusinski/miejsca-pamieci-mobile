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
  final ApiClient _api;

  const AccountRepository(this._api);

  Future<Account> me() async =>
      _parse(await _api.get('/api/v1/users/me') as Map<String, dynamic>);

  Future<Account> rename(String username) async => _parse(
    await _api.patch('/api/v1/users/me', body: {'username': username})
        as Map<String, dynamic>,
  );

  static Account _parse(Map<String, dynamic> json) => Account(
    id: (json['id'] as num).toInt(),
    // Not `username`: until the user changes it, that is a generated id.
    username: json['displayName'] as String? ?? '',
  );
}
