/// The single error type surfaced to UI code. [message] is already localized
/// and safe to show in a toast or error state.
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  /// The problem's `type`, when the server tells apart errors with one status.
  final String? type;

  const ApiException(this.message, [this.statusCode, this.type]);

  /// Too many of the user's entries wait for a moderator.
  static const tooManyPending = 'urn:memory-places:problem:too-many-pending';

  /// The server takes no more for now. The same request can work later.
  bool get isLimit => statusCode == 429 || type == tooManyPending;

  @override
  String toString() => message;
}
