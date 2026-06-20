import 'package:flutter/material.dart';

/// A custom widget that implements Tiered Image Loading + Hero transition.
/// 
/// 1. Instantly renders the cached thumbnail from the feed (via Hero + matching cacheWidth).
/// 2. Asynchronously fetches the mobile-resolution image in the background.
/// 3. Smoothly crossfades the mobile image on top of the thumbnail once loaded.
class TieredImageWidget extends StatefulWidget {
  final String thumbUrl;
  final String mobileUrl;
  final String heroTag;

  const TieredImageWidget({
    super.key,
    required this.thumbUrl,
    required this.mobileUrl,
    required this.heroTag,
  });

  @override
  State<TieredImageWidget> createState() => _TieredImageWidgetState();
}

class _TieredImageWidgetState extends State<TieredImageWidget> {
  bool _mobileLoaded = false;
  late ImageProvider _mobileProvider;

  @override
  void initState() {
    super.initState();
    // Use ResizeImage to downsample the decoded resolution in memory to a max of 1080 width.
    // This satisfies the "Bounded Image Decoding" requirement for the detail page.
    _mobileProvider = ResizeImage(
      NetworkImage(widget.mobileUrl),
      width: 1080,
    );
    _preloadMobileImage();
  }

  void _preloadMobileImage() {
    final stream = _mobileProvider.resolve(const ImageConfiguration());
    stream.addListener(
      ImageStreamListener(
        (info, synchronousCall) {
          if (mounted) {
            setState(() {
              _mobileLoaded = true;
            });
          }
        },
        onError: (exception, stackTrace) {
          // Graceful handling - if it fails, the thumbnail remains visible.
          debugPrint('Error preloading mobile image: $exception');
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Tier 1: Cached Feed Thumbnail.
        // Crucial optimization: Using the exact same cacheWidth (600) and hero tag
        // as the feed card ensures the image is loaded from memory cache instantly
        // without a single frame of blank/black/loading flicker.
        Hero(
          tag: widget.heroTag,
          child: Image.network(
            widget.thumbUrl,
            fit: BoxFit.cover,
            cacheWidth: 600, // Matches the Feed's cacheWidth exactly
            errorBuilder: (context, error, stackTrace) {
              return const Center(
                child: Icon(Icons.broken_image, color: Colors.grey, size: 40),
              );
            },
          ),
        ),

        // Tier 2: Faded-in Mobile Image.
        // Decoded at 1080px wide (downsampled from original raw resolution) to fit RAM budget.
        AnimatedOpacity(
          opacity: _mobileLoaded ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
          child: Image(
            image: _mobileProvider,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              // Fallback silently to thumbnail if mobile high-res fails to load.
              return const SizedBox.shrink();
            },
          ),
        ),
      ],
    );
  }
}
