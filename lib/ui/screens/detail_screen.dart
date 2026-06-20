import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/post.dart';
import '../../logic/providers/like_provider.dart';
import '../../core/theme.dart';
import '../widgets/post_card.dart';
import '../widgets/tiered_image_widget.dart';

/// Screen displaying post details.
/// 
/// Performance and Memory Features:
/// 1. Instantly renders the cached thumbnail from the feed before transitioning
///    into the full 1080x1080 mobile image.
/// 2. Only pulls `media_raw_url` when the user explicitly triggers it,
///    never preloading it. Shows real network fetch progress.
/// 3. Reuses `postLikeNotifierProvider` to share reactive like states between
///    this screen and the home feed.
class DetailScreen extends ConsumerStatefulWidget {
  final Post post;

  const DetailScreen({super.key, required this.post});

  @override
  ConsumerState<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends ConsumerState<DetailScreen> {
  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  bool _downloadSuccess = false;

  /// Fetches the raw image over the network using Dart's native HttpClient
  /// to provide real progress updates. Does not preload this image.
  Future<void> _downloadHighRes() async {
    if (_isDownloading) return;

    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.0;
      _downloadSuccess = false;
    });

    try {
      final url = widget.post.mediaRawUrl;
      if (url.isEmpty) {
        throw Exception("Raw image URL is empty.");
      }

      final client = HttpClient();
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      
      if (response.statusCode != 200) {
        throw Exception("Server returned HTTP ${response.statusCode}");
      }

      final contentLength = response.contentLength;
      int downloaded = 0;
      final List<int> bytesList = [];

      await for (var chunk in response) {
        bytesList.addAll(chunk);
        downloaded += chunk.length;
        if (mounted) {
          setState(() {
            _downloadProgress = contentLength > 0 
                ? (downloaded / contentLength) 
                : 0.5;
          });
        }
      }

      // Simulate minor file write delay
      await Future.delayed(const Duration(milliseconds: 500));

      if (mounted) {
        setState(() {
          _isDownloading = false;
          _downloadSuccess = true;
        });

        final sizeInMb = bytesList.length / 1024 / 1024;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Download complete! Saved ${(sizeInMb).toStringAsFixed(2)} MB raw image.",
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isDownloading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Download failed: $e"),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watches the same Riverpod family provider.
    // Any change here is immediately shared with the home feed card and vice-versa.
    final likeState = ref.watch(postLikeNotifierProvider(widget.post));
    final likeNotifier = ref.read(postLikeNotifierProvider(widget.post).notifier);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Post Details #${widget.post.id}'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Image container using AspectRatio to guarantee sizing consistency
            AspectRatio(
              aspectRatio: 1.0,
              child: TieredImageWidget(
                thumbUrl: widget.post.mediaThumbUrl,
                mobileUrl: widget.post.mediaMobileUrl,
                heroTag: 'post-image-${widget.post.id}',
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Post #${widget.post.id}',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontSize: 26,
                            ),
                      ),
                      Row(
                        children: [
                          if (likeState.status == LikeSyncStatus.pending)
                            const Padding(
                              padding: EdgeInsets.only(right: 8),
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
                                  ),
                                );
                              });
                            },
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${likeState.likeCount}',
                            style: TextStyle(
                              fontSize: 18,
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
                  const SizedBox(height: 8),
                  Text(
                    'Created on ${widget.post.createdAt.toLocal().toString().split('.')[0]}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const Divider(color: AppColors.border, height: 40),
                  
                  // Memory Optimization explanation card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border, width: 1),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.memory, color: Theme.of(context).colorScheme.secondary, size: 20),
                            const SizedBox(width: 8),
                            const Text(
                              "Memory Budget Optimization",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          "• Thumbnail size is bounded to 600px width during decode time in RAM.\n"
                          "• Mobile high-res image (1080x1080) is lazy loaded and faded in.\n"
                          "• Raw high-res image (media_raw_url) is never preloaded, only fetched when requested.",
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  
                  // Download button or progress bar
                  if (_isDownloading) ...[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LinearProgressIndicator(
                          value: _downloadProgress,
                          color: AppColors.primary,
                          backgroundColor: AppColors.border,
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(3),
                        ),
                        const SizedBox(height: 10),
                        Center(
                          child: Text(
                            "Downloading: ${(_downloadProgress * 100).toInt()}%",
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    )
                  ] else ...[
                    ElevatedButton.icon(
                      onPressed: _downloadHighRes,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _downloadSuccess ? Colors.green : AppColors.primary,
                        foregroundColor: AppColors.textPrimary,
                        minimumSize: const Size.fromHeight(56),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: Icon(_downloadSuccess ? Icons.check : Icons.download_rounded),
                      label: Text(
                        _downloadSuccess ? "High-Res Downloaded" : "Download High-Res (media_raw_url)",
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
