/// Data model representing a post.
/// Maps to the Supabase `posts` table and handles relation mapping for `user_likes`.
class Post {
  final String id;
  final DateTime createdAt;
  final String mediaThumbUrl;
  final String mediaMobileUrl;
  final String mediaRawUrl;
  final int likeCount;
  final bool isLiked;

  const Post({
    required this.id,
    required this.createdAt,
    required this.mediaThumbUrl,
    required this.mediaMobileUrl,
    required this.mediaRawUrl,
    required this.likeCount,
    required this.isLiked,
  });

  Post copyWith({
    String? id,
    DateTime? createdAt,
    String? mediaThumbUrl,
    String? mediaMobileUrl,
    String? mediaRawUrl,
    int? likeCount,
    bool? isLiked,
  }) {
    return Post(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      mediaThumbUrl: mediaThumbUrl ?? this.mediaThumbUrl,
      mediaMobileUrl: mediaMobileUrl ?? this.mediaMobileUrl,
      mediaRawUrl: mediaRawUrl ?? this.mediaRawUrl,
      likeCount: likeCount ?? this.likeCount,
      isLiked: isLiked ?? this.isLiked,
    );
  }

  /// Parses a Post from a Supabase JSON payload.
  /// 
  /// The [currentUserId] is used to scan the list of `user_likes` associated
  /// with this post to determine if the current user has liked it.
  factory Post.fromJson(Map<String, dynamic> json, String currentUserId) {
    // user_likes is returned as a list of maps due to the postgrest join select:
    // select('*, user_likes(user_id)')
    final userLikes = json['user_likes'] as List?;
    final isLiked = userLikes != null &&
        userLikes.any((like) => like['user_id']?.toString() == currentUserId);

    return Post(
      id: json['id']?.toString() ?? '',
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at']) 
          : DateTime.now(),
      mediaThumbUrl: json['media_thumb_url']?.toString() ?? '',
      mediaMobileUrl: json['media_mobile_url']?.toString() ?? '',
      mediaRawUrl: json['media_raw_url']?.toString() ?? '',
      likeCount: json['like_count'] is int 
          ? json['like_count'] as int 
          : int.tryParse(json['like_count']?.toString() ?? '0') ?? 0,
      isLiked: isLiked,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Post &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          createdAt == other.createdAt &&
          mediaThumbUrl == other.mediaThumbUrl &&
          mediaMobileUrl == other.mediaMobileUrl &&
          mediaRawUrl == other.mediaRawUrl &&
          likeCount == other.likeCount &&
          isLiked == other.isLiked;

  @override
  int get hashCode =>
      id.hashCode ^
      createdAt.hashCode ^
      mediaThumbUrl.hashCode ^
      mediaMobileUrl.hashCode ^
      mediaRawUrl.hashCode ^
      likeCount.hashCode ^
      isLiked.hashCode;
}
