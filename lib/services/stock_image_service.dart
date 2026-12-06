import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

import 'app_log_service.dart';

/// A usable stock photo + the attribution its license requires.
class StockPhoto {
  final Uint8List bytes;
  /// Ready-made credit line, e.g. `"Tide"` by Ann is licensed under CC BY 2.0.
  final String credit;

  /// Page describing the license / source work (optional; some providers
  /// omit it).
  final String? licenseUrl;

  const StockPhoto({
    required this.bytes,
    required this.credit,
    this.licenseUrl,
  });
}

/// Keyless stock-photo lookup through the Openverse API (CC-licensed
/// images indexed from Flickr, Wikimedia, museums, ...).
///
/// This is the only CubicSlide Maker feature that sends text off-device
/// without a cloud model: the (shortened) image query goes to
/// api.openverse.org and the photo is fetched from its host. Anonymous
/// limits are generous (100/min, 1000/day) and every result carries a
/// commercial-allowed license, so the credit line must travel with the
/// image (exports render it).
class StockImageService extends GetxService {
  static const endpoint = 'https://api.openverse.org/v1/images/';

  /// Downloads above this are rejected before buffering (decompression
  /// and memory guard).
  static const maxDownloadBytes = 12 * 1024 * 1024;

  /// Longest edge of the stored photo — enough for 16:9 cards and PDF
  /// export, small enough to keep decks + exports light.
  static const targetLongEdge = 1280;

  /// Candidates tried per query before giving up (hosts sometimes
  /// hotlink-block or serve dead links).
  static const candidatesPerQuery = 6;

  static Future<StockImageService> init() async => StockImageService();

  final _client = http.Client();
  final _cache = <String, StockPhoto?>{};

  /// Builds the Openverse search URL for [query].
  /// Pure — unit-tested.
  static Uri buildQuery(String query, {int pageSize = 12}) {
    return Uri.parse(endpoint).replace(queryParameters: {
      'q': searchTermsFor(query),
      'license_type': 'commercial',
      'page_size': '$pageSize',
    });
  }

  /// Narrows a long model-written image brief ("a photorealistic
  /// abstract quantum computer core with glowing blue circuits") to the
  /// handful of concrete nouns a keyword search needs. Pure — unit-tested.
  static String searchTermsFor(String query) {
    const noise = {
      'a', 'an', 'the', 'of', 'with', 'and', 'for', 'in', 'on', 'from',
      'photo', 'photograph', 'photorealistic', 'realistic', 'professional',
      'high', 'quality', 'hd', '4k', '8k', 'resolution', 'image', 'picture',
      'illustration', 'style', 'styled', 'background', 'abstract',
      'cinematic', 'stunning', 'beautiful', 'detail', 'detailed',
      'minimalist', 'modern', 'clean', 'shot', 'render', 'rendering',
      'digital', 'art', 'artwork',
    };
    final words = query
        .replaceAll(RegExp(r'[^a-zA-Z0-9\s,-]'), ' ')
        .split(RegExp(r'[\s,]+'))
        .map((w) => w.trim().toLowerCase())
        .where((w) => w.isNotEmpty && !noise.contains(w));
    return words.take(6).join(' ');
  }

  @override
  void onClose() {
    _client.close();
    super.onClose();
  }

  /// Finds, downloads and normalizes one usable photo for [query].
  /// Returns null when the query empties out, nothing is found or every
  /// candidate fails to download — callers fall back to the next image
  /// source. Never throws.
  Future<StockPhoto?> find(String query,
      {Duration timeout = const Duration(seconds: 12)}) async {
    final terms = searchTermsFor(query);
    if (terms.isEmpty) return null;
    if (_cache.containsKey(terms)) return _cache[terms];

    StockPhoto? result;
    try {
      final res = await _client
          .get(buildQuery(terms))
          .timeout(timeout, onTimeout: () => http.Response('timeout', 408));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final results = decoded is Map ? decoded['results'] : null;
        if (results is List) {
          for (final r in results.take(candidatesPerQuery)) {
            if (r is! Map) continue;
            final url = (r['url'] ?? '').toString();
            if (url.isEmpty || _isRasterUrl(url) == false) continue;
            final bytes = await _download(url, timeout);
            if (bytes == null) continue;
            final shrunk = await compute(_normalize, bytes);
            if (shrunk == null) continue;
            final attribution = (r['attribution'] ?? '').toString().trim();
            final creator = (r['creator'] ?? '').toString().trim();
            final license = [
              (r['license'] ?? '').toString().toUpperCase(),
              (r['license_version'] ?? '').toString(),
            ].where((e) => e.isNotEmpty).join(' ');
            result = StockPhoto(
              bytes: shrunk,
              credit: attribution.isNotEmpty
                  ? attribution
                  : [
                      if (creator.isNotEmpty) creator,
                      if (license.isNotEmpty) license,
                      (r['source'] ?? '').toString(),
                    ].where((e) => e.isNotEmpty).join(' · '),
              licenseUrl: (r['license_url'] ?? '').toString().isEmpty
                  ? null
                  : (r['license_url']).toString(),
            );
            break;
          }
        }
      } else {
        _log('Openverse search failed', 'HTTP ${res.statusCode}');
      }
    } catch (e) {
      _log('Stock photo lookup failed', e);
    }
    // Only successes are cached: a null here usually means a transient
    // network/host failure, and caching it would poison every retry for
    // the rest of the session (manual "Find Stock Photo" taps included).
    if (result != null) _cache[terms] = result;
    return result;
  }

  /// SVG and other vector/odd types can't be rasterized by `package:image`.
  static bool? _isRasterUrl(String url) {
    final ext = Uri.tryParse(url)?.path.toLowerCase().split('.').last;
    if (ext == null) return true; // extension-less: let magic bytes decide
    return const {'jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp'}.contains(ext);
  }

  /// Streams the file so [maxDownloadBytes] is enforced mid-transfer and
  /// validates magic bytes before returning.
  Future<Uint8List?> _download(String url, Duration timeout) async {
    try {
      final req = http.Request('GET', Uri.parse(url))
        ..headers['User-Agent'] = 'CubicLM/1.0';
      final res = await _client.send(req).timeout(timeout);
      if (res.statusCode != 200) {
        await res.stream.drain<void>().timeout(const Duration(seconds: 2));
        return null;
      }
      final declared = res.contentLength;
      if (declared != null && declared > maxDownloadBytes) return null;

      final builder = BytesBuilder(copy: false);
      await for (final chunk in res.stream.timeout(timeout)) {
        builder.add(chunk);
        if (builder.length > maxDownloadBytes) return null;
      }
      final bytes = builder.takeBytes();
      // Skip tiny files (tracking pixels / broken thumbs) and non-images.
      if (bytes.length < 2048 || !_hasImageMagic(bytes)) return null;
      return bytes;
    } catch (e) {
      _log('Stock photo download failed', e);
      return null;
    }
  }

  static bool _hasImageMagic(Uint8List b) {
    if (b.length < 12) return false;
    final jpeg = b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF;
    final png = b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47;
    final gif = b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46;
    final webp = ascii.decode(b.sublist(0, 4), allowInvalid: true) == 'RIFF' &&
        ascii.decode(b.sublist(8, 12), allowInvalid: true) == 'WEBP';
    return jpeg || png || gif || webp;
  }

  /// Decodes on an isolate and re-encodes as a long-edge-capped JPEG.
  /// Undecodable input (unsupported codec, truncated file) → null.
  static Uint8List? _normalize(Uint8List bytes) {
    try {
      final image = img.decodeImage(bytes);
      if (image == null || image.width < 200 || image.height < 150) {
        return null;
      }
      var out = image;
      final longEdge = image.width > image.height ? image.width : image.height;
      if (longEdge > targetLongEdge) {
        if (image.width >= image.height) {
          out = img.copyResize(image, width: targetLongEdge);
        } else {
          out = img.copyResize(image, height: targetLongEdge);
        }
      }
      return Uint8List.fromList(img.encodeJpg(out, quality: 82));
    } catch (_) {
      return null;
    }
  }

  void _log(String message, Object e) {
    try {
      Get.find<AppLogService>().warning(message,
          details: '$e', category: LogCategory.chat);
    } catch (_) {}
  }
}
