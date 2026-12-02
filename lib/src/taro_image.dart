import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:taro/src/taro.dart';

/// [TaroImage] is an [ImageProvider] that loads images from the network and caches them.
@immutable
class TaroImage extends ImageProvider<TaroImage> {
  /// Creates a [TaroImage].
  const TaroImage(
    this.url, {
    this.scale = 1.0,
    this.useHeadersHashCode = false,
    this.headers = const {},
    this.checkMaxAgeIfExist = false,
    this.ifThrowMaxAgeHeaderError = false,
    this.customCacheDuration,
  });

  /// The URL from which the image is loaded.
  final String url;

  /// The scale to place in the [ImageInfo] object of the image.
  final double scale;

  /// Use network options to identify instances.
  /// If [useHeadersHashCode] is true, the [headers] and other options are used to identify instances.
  /// This is useful when different headers or cache policies should create separate cache entries.
  final bool useHeadersHashCode;

  /// The HTTP headers that will be used in the GET request.
  final Map<String, String> headers;

  /// If true, the method checks the cache-control: max-age.
  final bool checkMaxAgeIfExist;

  /// If true, the method throws an exception if the max-age header is invalid.
  final bool ifThrowMaxAgeHeaderError;

  /// Custom cache duration. If set, this overrides the cache-control header.
  final Duration? customCacheDuration;

  @override
  Future<TaroImage> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<TaroImage>(this);
  }

  @override
  ImageStreamCompleter loadImage(TaroImage key, ImageDecoderCallback decode) {
    // Ownership of this controller is handed off to [_loadAsync]; it is that
    // method's responsibility to close the controller's stream when the image
    // has been loaded or an error is thrown.
    final chunkEvents = StreamController<ImageChunkEvent>();

    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, chunkEvents, decode: decode),
      chunkEvents: chunkEvents.stream,
      scale: key.scale,
      debugLabel: key.url,
      informationCollector: () => [
        DiagnosticsProperty<ImageProvider>('Image provider', this),
        DiagnosticsProperty<TaroImage>('Image key', key),
      ],
    );
  }

  Future<ui.Codec> _loadAsync(
    TaroImage key,
    StreamController<ImageChunkEvent> chunkEvents, {
    required ImageDecoderCallback decode,
  }) async {
    try {
      assert(key == this);
      final bytes = await Taro.instance.loadBytes(
        key.url,
        headers: key.headers,
        checkMaxAgeIfExist: key.checkMaxAgeIfExist,
        ifThrowMaxAgeHeaderError: key.ifThrowMaxAgeHeaderError,
        customCacheDuration: key.customCacheDuration,
      );

      return await decode(await ui.ImmutableBuffer.fromUint8List(bytes));
    } catch (e) {
      // Depending on where the exception was thrown, the image cache may not
      // have had a chance to track the key in the cache at all.
      // Schedule a microtask to give the cache a chance to add the key.
      scheduleMicrotask(() {
        PaintingBinding.instance.imageCache.evict(key);
      });
      rethrow;
    } finally {
      unawaited(chunkEvents.close());
    }
  }

  @override
  bool operator ==(Object other) {
    if (other.runtimeType != runtimeType) {
      return false;
    }

    return other is TaroImage &&
        other.useHeadersHashCode == useHeadersHashCode &&
        other.url == url &&
        other.scale == scale &&
        (!useHeadersHashCode ||
            (mapEquals(other.headers, headers) &&
                other.checkMaxAgeIfExist == checkMaxAgeIfExist &&
                other.ifThrowMaxAgeHeaderError == ifThrowMaxAgeHeaderError &&
                other.customCacheDuration == customCacheDuration));
  }

  @override
  int get hashCode => useHeadersHashCode
      ? Object.hash(
          url,
          scale,
          useHeadersHashCode,
          Object.hashAllUnordered(
            headers.entries.map((e) => Object.hash(e.key, e.value)),
          ),
          checkMaxAgeIfExist,
          ifThrowMaxAgeHeaderError,
          customCacheDuration,
        )
      : Object.hash(url, scale, useHeadersHashCode);

  @override
  String toString() =>
      ''
      '${objectRuntimeType(this, 'TaroImage')}(url: $url, scale: $scale, useHeadersHashCode: $useHeadersHashCode, headers: $headers, checkMaxAgeIfExist: $checkMaxAgeIfExist, ifThrowMaxAgeHeaderError: $ifThrowMaxAgeHeaderError, customCacheDuration: $customCacheDuration)';
}
