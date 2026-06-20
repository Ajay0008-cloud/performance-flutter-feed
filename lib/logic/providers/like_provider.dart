import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/post.dart';
import '../../data/repositories/post_repository.dart';

/// Sync status of the post like with the backend.
enum LikeSyncStatus {
  /// Local state matches the backend database.
  synced,
  /// Local state has been updated optimistically, network call is pending or running.
  pending,
  /// Network call failed, UI rolled back or is prompting user.
  failed,
}

/// State representing the reactive like count, status, and like indicator.
class PostLikeState {
  final bool isLiked;
  final int likeCount;
  final LikeSyncStatus status;
  final String? errorMessage;

  PostLikeState({
    required this.isLiked,
    required this.likeCount,
    required this.status,
    this.errorMessage,
  });

  PostLikeState copyWith({
    bool? isLiked,
    int? likeCount,
    LikeSyncStatus? status,
    String? errorMessage,
  }) {
    return PostLikeState(
      isLiked: isLiked ?? this.isLiked,
      likeCount: likeCount ?? this.likeCount,
      status: status ?? this.status,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

/// Riverpod family notifier managing the lifecycle of a post's like state.
/// 
/// Complies with Riverpod 3.0: extends standard [Notifier], accepts the param
/// [post] in the constructor, and clears timers via [ref.onDispose].
class PostLikeNotifier extends Notifier<PostLikeState> {
  final Post post;
  PostLikeNotifier(this.post);

  Timer? _debounceTimer;
  PostLikeState? _previousState;

  @override
  PostLikeState build() {
    // In Riverpod 3.0, the Notifier can be recreated on rebuilds.
    // Registering the timer cleanup inside ref.onDispose protects against memory leaks.
    ref.onDispose(() {
      _debounceTimer?.cancel();
    });

    return PostLikeState(
      isLiked: post.isLiked,
      likeCount: post.likeCount,
      status: LikeSyncStatus.synced,
    );
  }

  /// Toggles the like state optimistically in the UI.
  /// 
  /// Updates local state instantly, debounces the actual Supabase RPC call,
  /// and automatically reverts on failure while showing a snackbar.
  void toggleLike(void Function(String message) onError) {
    // 1. Cache the last synced state to act as our rollback safety net.
    if (state.status == LikeSyncStatus.synced) {
      _previousState = state;
    }

    final newIsLiked = !state.isLiked;
    final newLikeCount = state.likeCount + (newIsLiked ? 1 : -1);

    // 2. Optimistic Update: Instantly render the toggled state.
    state = state.copyWith(
      isLiked: newIsLiked,
      likeCount: newLikeCount,
      status: LikeSyncStatus.pending,
      errorMessage: null,
    );

    // 3. Debounce: Cancel previous timer so multiple clicks coalesces.
    _debounceTimer?.cancel();

    // 4. Send call only when user stops tapping for 1.2 seconds.
    _debounceTimer = Timer(const Duration(milliseconds: 1200), () {
      _syncWithServer(onError);
    });
  }

  /// Communicates the final state to Supabase.
  Future<void> _syncWithServer(void Function(String message) onError) async {
    final finalIsLiked = state.isLiked;
    final previousIsLiked = _previousState?.isLiked ?? post.isLiked;

    // Coalescing: If the final state matches the starting state (even number of clicks),
    // we don't need to write to the database at all. Reset to synced.
    if (finalIsLiked == previousIsLiked) {
      state = state.copyWith(
        status: LikeSyncStatus.synced,
        errorMessage: null,
      );
      _previousState = null;
      return;
    }

    try {
      final repository = ref.read(postRepositoryProvider);
      
      // Call standard REST API RPC
      await repository.toggleLikePost(post.id);

      // RPC succeeded. Finalize status to synced.
      state = state.copyWith(
        status: LikeSyncStatus.synced,
        errorMessage: null,
      );
      _previousState = null;
    } catch (e) {
      // Revert UI to the previous stable state if RPC fails.
      if (_previousState != null) {
        state = _previousState!.copyWith(
          status: LikeSyncStatus.failed,
          errorMessage: e.toString(),
        );
      } else {
        state = state.copyWith(
          isLiked: post.isLiked,
          likeCount: post.likeCount,
          status: LikeSyncStatus.failed,
          errorMessage: e.toString(),
        );
      }
      
      // Trigger error SnackBar callback in the UI layer
      onError("Couldn't update like, please check your connection.");
    }
  }
}

/// Provider family for isolated post likes.
final postLikeNotifierProvider =
    NotifierProvider.family<PostLikeNotifier, PostLikeState, Post>(PostLikeNotifier.new);
