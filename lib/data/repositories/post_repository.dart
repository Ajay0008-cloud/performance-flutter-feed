import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/supabase_client.dart';
import '../models/post.dart';

/// Repository responsible for all network interactions with the Supabase database.
class PostRepository {
  final SupabaseClient _supabase;
  
  /// Hardcoded user_id for testing as specified by constraints.
  static const String currentUserId = 'user_123';

  /// Detects if we are in mock mode due to unconfigured/placeholder Supabase URL.
  bool get isMockMode {
    try {
      final url = _supabase.rest.url;
      return url.contains('your-project-ref') || url.isEmpty;
    } catch (_) {
      return true;
    }
  }

  /// In-memory mock database of posts.
  final List<Map<String, dynamic>> _mockDb = List.generate(30, (index) {
    final id = index + 10;
    return {
      'id': 'post_$id',
      'created_at': DateTime.now().subtract(Duration(hours: index)).toIso8601String(),
      'media_thumb_url': 'https://picsum.photos/id/$id/600/600',
      'media_mobile_url': 'https://picsum.photos/id/$id/1080/1080',
      'media_raw_url': 'https://picsum.photos/id/$id/3000/3000',
      'like_count': (id * 7) % 23,
      'user_likes': <Map<String, String>>[],
    };
  });

  PostRepository(this._supabase);

  /// Fetches a paginated page of posts ordered by created_at descending.
  /// 
  /// Uses a standard Postgrest REST query mapping the `posts` table and left-joining
  /// the `user_likes` table filtered by the current user.
  /// 
  /// [page] is the 0-indexed page number.
  /// [pageSize] is the number of records to load.
  Future<List<Post>> fetchPosts({required int page, required int pageSize}) async {
    if (isMockMode) {
      // Simulate network latency.
      await Future.delayed(const Duration(milliseconds: 600));
      final startIndex = page * pageSize;
      if (startIndex >= _mockDb.length) return [];
      final endIndex = (startIndex + pageSize).clamp(0, _mockDb.length);
      final pageItems = _mockDb.sublist(startIndex, endIndex);
      return pageItems.map((json) => Post.fromJson(json, currentUserId)).toList();
    }

    final startIndex = page * pageSize;
    final endIndex = startIndex + pageSize - 1;

    // Plain REST call to fetch posts and left join user_likes for user_123.
    // The range limits the result to achieve pagination.
    final response = await _supabase
        .from('posts')
        .select('*, user_likes(user_id)')
        .order('created_at', ascending: false)
        .range(startIndex, endIndex);

    final list = response as List;
    return list.map((json) => Post.fromJson(json, currentUserId)).toList();
  }

  /// Calls the database function `toggle_like` to toggle the like state for a post.
  /// 
  /// If the user has not liked the post, it inserts a user_likes row and increments like_count.
  /// If the user has liked the post, it deletes the user_likes row and decrements like_count.
  Future<void> toggleLikePost(String postId) async {
    if (isMockMode) {
      // Simulate network latency.
      await Future.delayed(const Duration(milliseconds: 400));
      final index = _mockDb.indexWhere((item) => item['id'] == postId);
      if (index != -1) {
        final item = _mockDb[index];
        final List userLikes = List.from(item['user_likes'] ?? []);
        final hasLiked = userLikes.any((like) => like['user_id'] == currentUserId);
        
        if (hasLiked) {
          userLikes.removeWhere((like) => like['user_id'] == currentUserId);
          item['like_count'] = (item['like_count'] as int) - 1;
        } else {
          userLikes.add({'user_id': currentUserId});
          item['like_count'] = (item['like_count'] as int) + 1;
        }
        item['user_likes'] = userLikes;
      }
      return;
    }

    await _supabase.rpc('toggle_like', params: {
      'post_id': postId,
      'user_id': currentUserId,
    });
  }
}

/// Provider that exposes the repository instance.
final postRepositoryProvider = Provider<PostRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return PostRepository(supabase);
});
