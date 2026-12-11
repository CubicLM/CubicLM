/// CubicApp on-device preview: device info, app launch, and
/// MediaProjection screenshot capture of a launched app.
///
/// Native side lives in MainActivity (`com.cubiclm.app/screen_capture`
/// channel) + ScreenCaptureService (foreground mediaProjection
/// service): consent dialog → launch target app → wait → capture
/// one frame to cache/preview_capture.png → CubicLM returns front.
/// Everything degrades to null/false off-Android.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

class ScreenCaptureService {
  ScreenCaptureService._();

  static const _channel =
      MethodChannel('com.cubiclm.app/screen_capture');

  /// {model, androidVersion, totalRamBytes, availRamBytes,
  /// freeStorageBytes, totalStorageBytes} — empty map on failure.
  static Future<Map<String, dynamic>> deviceInfo() async {
    try {
      final m = await _channel.invokeMapMethod<String, dynamic>(
        'getDeviceInfo',
      );
      return m ?? const {};
    } catch (_) {
      return const {};
    }
  }

  /// Launches [packageId]'s main activity. False when not
  /// installed / no launcher intent.
  static Future<bool> launchApp(String packageId) async {
    if (packageId.isEmpty) return false;
    try {
      return await _channel.invokeMethod<bool>('launchApp', {
            'packageId': packageId,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Full capture flow: asks for MediaProjection consent, launches
  /// [packageId], waits for the native service to write the PNG,
  /// and returns its path (null on denial/timeout/failure).
  static Future<String?> captureApp(String packageId) async {
    if (packageId.isEmpty) return null;
    try {
      final dir = await getApplicationCacheDirectory();
      final file = File(
          '${dir.path}${Platform.pathSeparator}preview_capture.png');
      final before = file.existsSync() ? file.lastModifiedSync() : null;
      final resp = await _channel.invokeMapMethod<String, dynamic>(
        'captureApp',
        {'packageId': packageId},
      );
      if (resp == null || resp['ok'] != true) return null;
      final deadline = DateTime.now().add(const Duration(seconds: 20));
      while (DateTime.now().isBefore(deadline)) {
        if (file.existsSync()) {
          final m = file.lastModifiedSync();
          if (before == null || m.isAfter(before)) return file.path;
        }
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
