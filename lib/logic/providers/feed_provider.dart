import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/post.dart';
import '../../data/repositories/post_repository.dart';

/// State of the paginated feed.
class FeedState {
  final List<Post> posts;
  final bool isLoading;
  final bool isLoadMoreLoading;
  final String? errorMessage;
  final bool hasReachedMax;

  FeedState({
    required this.posts,
    required this.isLoading,
    required this.isLoadMoreLoading,
    this.errorMessage,
    required this.hasReachedMax,
  });

  /// Factory constructor representing the default initial state.
  FeedState.initial()
      : posts = const [],
        isLoading = true,
        isLoadMoreLoading = false,
        errorMessage = null,
        hasReachedMax = false;

  FeedState copyWith({
    List<Post>? posts,
    bool? isLoading,
    bool? isLoadMoreLoading,
    String? errorMessage,
    bool? hasReachedMax,
  }) {
    return FeedState(
      posts: posts ?? this.posts,
      isLoading: isLoading ?? this.isLoading,
      isLoadMoreLoading: isLoadMoreLoading ?? this.isLoadMoreLoading,
      errorMessage: errorMessage ?? this.errorMessage,
      hasReachedMax: hasReachedMax ?? this.hasReachedMax,
    );
  }
}

/// Riverpod notifier managing the infinite feed list, pagination index, and loading states.
/// 
/// Complies with Riverpod 3.0 by extending the unified [Notifier] class.
class FeedNotifier extends Notifier<FeedState> {
  int _currentPage = 0;
  static const int _pageSize = 10;

  @override
  FeedState build() {
    // Schedule initial load on first build
    Future.microtask(() => _loadFirstPage());
    return FeedState.initial();
  }

  /// Pulls the first page from the Supabase database. Resets page indexing.
  Future<void> _loadFirstPage() async {
    state = state.copyWith(isLoading: true, errorMessage: null, hasReachedMax: false);
    try {
      _currentPage = 0;
      final repository = ref.read(postRepositoryProvider);
      final posts = await repository.fetchPosts(page: _currentPage, pageSize: _pageSize);
      
      state = state.copyWith(
        posts: posts,
        isLoading: false,
        hasReachedMax: posts.length < _pageSize,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      );
    }
  }

  /// Refreshes the feed, resetting the paginated data.
  Future<void> refresh() async {
    await _loadFirstPage();
  }

  /// Appends the next set of posts to the existing feed if not already loading.
  Future<void> loadNextPage() async {
    if (state.isLoadMoreLoading || state.hasReachedMax || state.isLoading) return;

    // Transition state to show pagination indicator
    state = state.copyWith(isLoadMoreLoading: true, errorMessage: null);
    final nextPage = _currentPage + 1;
    
    try {
      final repository = ref.read(postRepositoryProvider);
      final posts = await repository.fetchPosts(page: nextPage, pageSize: _pageSize);

      state = state.copyWith(
        posts: [...state.posts, ...posts],
        isLoadMoreLoading: false,
        hasReachedMax: posts.length < _pageSize,
      );
      _currentPage = nextPage;
    } catch (e) {
      // Gracefully persist current posts but surface load error message in the UI
      state = state.copyWith(
        isLoadMoreLoading: false,
        errorMessage: e.toString(),
      );
    }
  }
}

/// Provider exposing the paginated feed notifier (auto-disposes when not observed).
final feedNotifierProvider = NotifierProvider.autoDispose<FeedNotifier, FeedState>(FeedNotifier.new);
