import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/post.dart';
import '../../logic/providers/like_provider.dart';
import '../../core/theme.dart';
import '../screens/detail_screen.dart';

/// A card displaying a post in the feed.
/// 
/// Performance Optimizations Implemented:
/// 1. [RepaintBoundary]: Wraps the entire card. The card features rounded corners,
///    clipping, and a large blur BoxShadow. Rendering these requires heavy shadow math
///    and anti-aliasing. A RepaintBoundary caches this card on its own raster layer,
///    meaning Flutter only draws it once and repositions it during scroll, avoiding frame drops.
/// 2. Bounded Image Decoding: Sets `cacheWidth: 600` on the thumbnail. This downsamples
///    the image at decode time to fit mobile viewports, slashing RAM footprint.
/// 3. Fine-grained Rebuilds: Watches `postLikeNotifierProvider(post)` to isolate state changes.
///    Tapping like on post A only rebuilds this card, keeping the list view light.
class PostCard extends ConsumerWidget {
  final Post post;

  const PostCard({super.key, required this.post});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final likeState = ref.watch(postLikeNotifierProvider(post));
    final likeNotifier = ref.read(postLikeNotifierProvider(post).notifier);

    return RepaintBoundary(
      child: Card(
        elevation: 0,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(20),
            boxShadow: AppTheme.cardShadow,
            border: Border.all(color: AppColors.border, width: 1),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Tap image to go to Detail Page via Hero Transition
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => DetailScreen(post: post),
                      ),
                    );
                  },
                  child: SizedBox(
                    height: 260,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Hero(
                          tag: 'post-image-${post.id}',
                          child: Image.network(
                            post.mediaThumbUrl,
                            fit: BoxFit.cover,
                            // Memory downsampling during decode (Bounded Decoding)
                            // Width is capped at 600px, which fits mobile viewport needs.
                            // Explaining why: decodes directly to 600px width buffer in RAM
                            // rather than decoding the raw source (e.g. 3000x3000px) then resizing.
                            cacheWidth: 600,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                color: AppColors.border,
                                child: const Center(
                                  child: Icon(
                                    Icons.broken_image,
                                    size: 48,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        // Premium dark gradient overlay for visual contrast
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.65),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Card Footer containing info and optimistic actions
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Post #${post.id}',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Created ${post.createdAt.toLocal().toString().split('.')[0]}',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          if (likeState.status == LikeSyncStatus.pending)
                            const Padding(
                              padding: EdgeInsets.only(right: 10),
                              child: SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          AnimatedLikeButton(
                            isLiked: likeState.isLiked,
                            onTap: () {
                              likeNotifier.toggleLike((errorMessage) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(errorMessage),
                                    backgroundColor: Colors.redAccent,
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                );
                              });
                            },
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${likeState.likeCount}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: likeState.isLiked
                                  ? AppColors.primary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A micro-animated button that scale-bounces on toggle.
class AnimatedLikeButton extends StatefulWidget {
  final bool isLiked;
  final VoidCallback onTap;

  const AnimatedLikeButton({
    super.key,
    required this.isLiked,
    required this.onTap,
  });

  @override
  State<AnimatedLikeButton> createState() => _AnimatedLikeButtonState();
}

class _AnimatedLikeButtonState extends State<AnimatedLikeButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 180),
      vsync: this,
    );
    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.35)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.35, end: 1.0)
            .chain(CurveTween(curve: Curves.bounceIn)),
        weight: 50,
      ),
    ]).animate(_controller);
  }

  @override
  void didUpdateWidget(covariant AnimatedLikeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Trigger bounce scale transition if transitioning from unliked to liked
    if (widget.isLiked && !oldWidget.isLiked) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: IconButton(
        icon: Icon(
          widget.isLiked ? Icons.favorite : Icons.favorite_border,
          color: widget.isLiked ? AppColors.primary : AppColors.textSecondary,
          size: 28,
        ),
        onPressed: widget.onTap,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
        splashRadius: 20,
      ),
    );
  }
}
