import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'platform_image_stub.dart'
    if (dart.library.io) 'platform_image_io.dart';

/// Displays an image from a network/blob URL, a `data:image/...;base64,...`
/// inline image URI (stored in Firestore), or a local file path on IO platforms.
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

  static const int _maxDecodedCacheEntries = 32;
  static final LinkedHashMap<String, Uint8List> _dataUriCache =
      LinkedHashMap<String, Uint8List>();

  static bool _isDataUri(String value) =>
      value.length > 11 && value.substring(0, 11).toLowerCase() == 'data:image/';

  static bool _isNetworkLikePath(String value) {
    final lower = value.toLowerCase();
    return lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('blob:');
  }

  static Uint8List? _decodeDataUri(String uri) {
    final cached = _dataUriCache.remove(uri);
    if (cached != null) {
      _dataUriCache[uri] = cached;
      return cached;
    }

    final commaIndex = uri.indexOf(',');
    if (commaIndex == -1 || commaIndex + 1 >= uri.length) return null;
    try {
      final bytes = base64Decode(uri.substring(commaIndex + 1));
      if (_dataUriCache.length >= _maxDecodedCacheEntries) {
        _dataUriCache.remove(_dataUriCache.keys.first);
      }
      _dataUriCache[uri] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isDataUri(path)) {
      final bytes = _decodeDataUri(path);
      if (bytes != null && bytes.isNotEmpty) {
        return Image.memory(
          bytes,
          fit: fit,
          width: width,
          height: height,
          cacheWidth: cacheWidth,
          cacheHeight: cacheHeight,
          gaplessPlayback: true,
          errorBuilder: errorBuilder,
        );
      }
      if (errorBuilder != null) {
        return errorBuilder!(
          context,
          const FormatException('Invalid base64 image data URI'),
          null,
        );
      }
      return SizedBox(width: width, height: height);
    }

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
