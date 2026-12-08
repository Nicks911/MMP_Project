import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'platform_image_stub.dart'
    if (dart.library.io) 'platform_image_io.dart';

/// Displays an image from either a network/blob/data URL (including Flutter Web
/// `image_picker` results) or a local file path on IO platforms.
class PlatformImage extends StatelessWidget {
  const PlatformImage({
    super.key,
    required this.path,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.cacheWidth,
    this.cacheHeight,
    this.errorBuilder,
  });

  final String path;
  final BoxFit fit;
  final double? width;
  final double? height;
  final int? cacheWidth;
  final int? cacheHeight;
  final ImageErrorWidgetBuilder? errorBuilder;

  static bool _isNetworkLikePath(String value) {
    final lower = value.toLowerCase();
    return lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('blob:') ||
        lower.startsWith('data:');
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || _isNetworkLikePath(path)) {
      return Image.network(
        path,
        fit: fit,
        width: width,
        height: height,
        cacheWidth: cacheWidth,
        cacheHeight: cacheHeight,
        gaplessPlayback: true,
        errorBuilder: errorBuilder,
      );
    }
    return buildLocalFileImage(
      path,
      fit: fit,
      width: width,
      height: height,
      cacheWidth: cacheWidth,
      cacheHeight: cacheHeight,
      errorBuilder: errorBuilder,
    );
  }
}
