import 'package:flutter/foundation.dart' show immutable;

int? _int(Object? value) => (value as num?)?.toInt();

DateTime? _date(Object? value) =>
    value == null ? null : DateTime.parse(value as String);

/// A place as listed on the forum. While an edit of it waits for a moderator,
/// others get it without the name, categories and photo.
@immutable
class ForumPlace {
  final int id;
  final String? name;
  final int? sortof;
  final int? period;
  final String? photo;
  final int threads;
  final DateTime? lastActivity;

  const ForumPlace({
    required this.id,
    required this.name,
    required this.sortof,
    required this.period,
    required this.threads,
    this.photo,
    this.lastActivity,
  });

  factory ForumPlace.fromJson(Map<String, dynamic> json) => ForumPlace(
    id: _int(json['id'])!,
    name: json['placeName'] as String?,
    sortof: _int(json['sortofId']),
    period: _int(json['periodId']),
    photo: json['thumbnailUrl'] as String?,
    threads: _int(json['threadCount']) ?? 0,
    lastActivity: _date(json['lastActivityAt']),
  );
}

/// How many forum places there are, in all and by period and type.
@immutable
class ForumCounts {
  final int total;
  final Map<int, int> periods;
  final Map<int, int> types;

  const ForumCounts({
    required this.total,
    required this.periods,
    required this.types,
  });

  factory ForumCounts.fromJson(Map<String, dynamic> json) {
    Map<int, int> counts(String key) => {
      for (final entry in json[key] as List)
        _int((entry as Map<String, dynamic>)['id'])!: _int(entry['count'])!,
    };
    return ForumCounts(
      total: _int(json['total'])!,
      periods: counts('periods'),
      types: counts('types'),
    );
  }
}

/// What a thread and a reply have in common.
@immutable
sealed class ForumEntry {
  final int id;
  final String content;
  final DateTime createdAt;

  /// Null when the account is gone.
  final int? authorId;
  final String? authorName;
  final bool authorIsModerator;
  final int likes;
  final bool liked;

  const ForumEntry({
    required this.id,
    required this.content,
    required this.createdAt,
    this.authorId,
    this.authorName,
    this.authorIsModerator = false,
    this.likes = 0,
    this.liked = false,
  });

  ForumEntry._fromJson(Map<String, dynamic> json)
    : id = _int(json['id'])!,
      content = (json['content'] ?? json['excerpt'] ?? '') as String,
      createdAt = _date(json['createdAt'])!,
      authorId = _int(json['userId']),
      authorName = json['authorName'] as String?,
      authorIsModerator = json['authorIsModerator'] as bool? ?? false,
      likes = _int(json['likeCount']) ?? 0,
      liked = json['likedByMe'] as bool? ?? false;

  bool isBy(int? userId) => userId != null && authorId == userId;
}

class ForumThread extends ForumEntry {
  final String title;
  final int replies;

  /// Only lists carry it.
  final DateTime? lastReply;

  const ForumThread({
    required super.id,
    required this.title,
    required super.content,
    required super.createdAt,
    super.authorId,
    super.authorName,
    super.authorIsModerator,
    super.likes,
    super.liked,
    this.replies = 0,
    this.lastReply,
  });

  /// Reads both the list entry, whose content is only the opening of the text,
  /// and the full thread.
  ForumThread.fromJson(super.json)
    : title = json['title'] as String,
      replies = _int(json['commentCount']) ?? 0,
      lastReply = _date(json['lastReplyAt']),
      super._fromJson();

  ForumThread copyWith({int? likes, bool? liked, int? replies}) => ForumThread(
    id: id,
    title: title,
    content: content,
    createdAt: createdAt,
    authorId: authorId,
    authorName: authorName,
    authorIsModerator: authorIsModerator,
    likes: likes ?? this.likes,
    liked: liked ?? this.liked,
    replies: replies ?? this.replies,
    lastReply: lastReply,
  );
}

class ForumReply extends ForumEntry {
  const ForumReply({
    required super.id,
    required super.content,
    required super.createdAt,
    super.authorId,
    super.authorName,
    super.authorIsModerator,
    super.likes,
    super.liked,
  });

  ForumReply.fromJson(super.json) : super._fromJson();

  ForumReply copyWith({String? content, int? likes, bool? liked}) => ForumReply(
    id: id,
    content: content ?? this.content,
    createdAt: createdAt,
    authorId: authorId,
    authorName: authorName,
    authorIsModerator: authorIsModerator,
    likes: likes ?? this.likes,
    liked: liked ?? this.liked,
  );
}
