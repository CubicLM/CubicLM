/// CubicFiles — Wireless Local Wi-Fi File Sharing HTTP Server.
library;

import 'dart:async';
import 'dart:io';
import 'package:mime/mime.dart';
import 'fs_entry.dart';

class WifiTransferService {
  HttpServer? _server;
  bool _running = false;
  int _port = 8080;
  String _sharedPath = '/storage/emulated/0';

  bool get isRunning => _running;
  int get port => _port;
  String get sharedPath => _sharedPath;

  /// Gets primary local Wi-Fi IPv4 address.
  Future<String> getLocalIp() async {
    try {
      for (var interface in await NetworkInterface.list()) {
        for (var addr in interface.addresses) {
          if (addr.type == InternetAddressType.IPv4 && !addr.isLoopback) {
            return addr.address;
          }
        }
      }
    } catch (_) {}
    return '127.0.0.1';
  }

  /// Starts the HTTP file sharing server.
  Future<bool> startServer({int port = 8080, String? rootPath}) async {
    if (_running) return true;
    _port = port;
    if (rootPath != null) _sharedPath = rootPath;

    try {
      _server = await HttpServer.bind(InternetAddress.anyIPv4, _port);
      _running = true;

      _server!.listen((HttpRequest request) async {
        await _handleRequest(request);
      });
      return true;
    } catch (_) {
      _running = false;
      return false;
    }
  }

  /// Stops the HTTP server.
  Future<void> stopServer() async {
    if (!_running) return;
    await _server?.close(force: true);
    _server = null;
    _running = false;
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final response = request.response;
    try {
      final reqPath = Uri.decodeComponent(request.uri.path);
      final targetPath = '$_sharedPath$reqPath';
      final entity = FileSystemEntity.typeSync(targetPath);

      if (entity == FileSystemEntityType.directory) {
        // Render simple HTML file index
        final dir = Directory(targetPath);
        final buf = StringBuffer();
        buf.write('<!DOCTYPE html><html><head><title>CubicFiles Web Share</title>');
        buf.write('<style>body{font-family:sans-serif;padding:20px;} a{display:block;padding:8px;text-decoration:none;border-bottom:1px solid #eee;color:#2563eb;} a:hover{background:#f1f5f9;}</style></head><body>');
        buf.write('<h2>CubicFiles Share: $reqPath</h2>');

        if (reqPath != '/') {
          buf.write('<a href="../">📁 .. (Parent Directory)</a>');
        }

        await for (final item in dir.list()) {
          final isDir = item is Directory;
          final name = fmBasename(item.path);
          final icon = isDir ? '📁' : '📄';
          final relPath = reqPath == '/' ? '' : reqPath;
          buf.write('<a href="$relPath/$name">$icon $name</a>');
        }

        buf.write('</body></html>');
        response.headers.contentType = ContentType.html;
        response.write(buf.toString());
        await response.close();
      } else if (entity == FileSystemEntityType.file) {
        final file = File(targetPath);
        final mimeType = lookupMimeType(targetPath) ?? 'application/octet-stream';
        response.headers.contentType = ContentType.parse(mimeType);
        response.headers.add('Content-Disposition', 'inline; filename="${fmBasename(targetPath)}"');
        await file.openRead().pipe(response);
      } else {
        response.statusCode = HttpStatus.notFound;
        response.write('404 Not Found');
        await response.close();
      }
    } catch (e) {
      response.statusCode = HttpStatus.internalServerError;
      response.write('Server Error: $e');
      await response.close();
    }
  }
}
