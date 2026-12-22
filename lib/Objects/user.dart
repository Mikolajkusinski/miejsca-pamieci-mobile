class User {
  final int id;
  final String username;
  final String email;

  const User({required this.id, required this.username, required this.email});

  factory User.fromJson(Map<String, dynamic> json) => User(
    id: json['user_id'] as int,
    username: json['username'] as String,
    email: json['email'] as String,
  );

  Map<String, dynamic> toJson() => {
    'user_id': id,
    'username': username,
    'email': email,
  };
}
