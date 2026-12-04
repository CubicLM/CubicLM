/// One-click deploy to Vercel or Netlify from the CubicWeb Builder.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

class DeployResult {
  final String url;
  final String provider;
  final String? projectId;
  const DeployResult(this.url, this.provider, {this.projectId});
}

class DeployService extends GetxService {

  /// Deploy project files to the specified provider.
  Future<DeployResult> deploy({
    required String provider, // 'vercel' or 'netlify'
    required String token,
    required String projectName,
    required Map<String, String> files,
    Map<String, Uint8List>? binaryFiles,
  }) async {
    final allBytes = <String, Uint8List>{
      for (final e in files.entries) e.key: Uint8List.fromList(utf8.encode(e.value)),
      if (binaryFiles != null) ...binaryFiles,
    };
    if (allBytes.isEmpty) {
      throw Exception('No files to deploy.');
    }
    switch (provider) {
      case 'vercel':
        return _deployVercel(
            token: token, projectName: projectName, files: allBytes);
      case 'netlify':
        return _deployNetlify(
            token: token, projectName: projectName, files: allBytes);
      default:
        throw Exception('Unknown provider: $provider');
    }
  }

  Future<DeployResult> _deployVercel({
    required String token,
    required String projectName,
    required Map<String, Uint8List> files,
  }) async {
    final fileList = <Map<String, String>>[
      for (final e in files.entries)
        {
          'file': e.key,
          'data': base64Encode(e.value),
          'encoding': 'base64',
        },
    ];

    final body = jsonEncode({
      'name': _slugify(projectName),
      'files': fileList,
      'projectSettings': {
        'framework': null,
      },
    });

    final res = await http
        .post(
          Uri.parse('https://api.vercel.com/v13/deployments'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: body,
        )
        .timeout(const Duration(seconds: 60));

    if (res.statusCode != 200 && res.statusCode != 201) {
      throw Exception('Vercel deploy failed (${res.statusCode}): ${res.body}');
    }

    final data = jsonDecode(res.body);
    final host = (data['url'] ?? '').toString();
    if (host.isEmpty) {
      throw Exception('Vercel deploy returned no URL.');
    }
    final url = host.startsWith('http') ? host : 'https://$host';
    return DeployResult(url, 'vercel', projectId: data['id']?.toString());
  }

  Future<DeployResult> _deployNetlify({
    required String token,
    required String projectName,
    required Map<String, Uint8List> files,
  }) async {
    final createRes = await http
        .post(
          Uri.parse('https://api.netlify.com/api/v1/sites'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'name': _slugify(projectName)}),
        )
        .timeout(const Duration(seconds: 30));

    if (createRes.statusCode != 200 && createRes.statusCode != 201) {
      throw Exception(
          'Netlify site creation failed (${createRes.statusCode}): ${createRes.body}');
    }

    final site = jsonDecode(createRes.body) as Map;
    final siteId = site['id']?.toString() ?? '';
    if (siteId.isEmpty) {
      throw Exception('Netlify returned no site id.');
    }

    // Netlify file-digest deploy: POST manifest { "/path": sha1 }, then PUT required files.
    final digestMap = <String, String>{};
    final bySha = <String, List<MapEntry<String, Uint8List>>>{};
    for (final e in files.entries) {
      final rel = e.key.startsWith('/') ? e.key : '/${e.key}';
      final digest = sha1.convert(e.value).toString();
      digestMap[rel] = digest;
      bySha.putIfAbsent(digest, () => []).add(MapEntry(rel, e.value));
    }

    final deployRes = await http
        .post(
          Uri.parse('https://api.netlify.com/api/v1/sites/$siteId/deploys'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'files': digestMap}),
        )
        .timeout(const Duration(seconds: 30));

    if (deployRes.statusCode != 200 && deployRes.statusCode != 201) {
      throw Exception(
          'Netlify deploy init failed (${deployRes.statusCode}): ${deployRes.body}');
    }

    final deployData = jsonDecode(deployRes.body) as Map;
    final deployId = deployData['id']?.toString() ?? '';
    final requiredShas =
        ((deployData['required'] as List?) ?? const []).map((e) => '$e').toSet();

    for (final sha in requiredShas) {
      final entries = bySha[sha];
      if (entries == null) continue;
      for (final entry in entries) {
        final encodedPath =
            entry.key.split('/').where((s) => s.isNotEmpty).map(Uri.encodeComponent).join('/');
        final putRes = await http
            .put(
              Uri.parse(
                  'https://api.netlify.com/api/v1/deploys/$deployId/files/$encodedPath'),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/octet-stream',
              },
              body: entry.value,
            )
            .timeout(const Duration(seconds: 60));
        if (putRes.statusCode < 200 || putRes.statusCode >= 300) {
          throw Exception(
              'Netlify upload failed for ${entry.key} (${putRes.statusCode})');
        }
      }
    }

    final url = (deployData['ssl_url'] ??
            deployData['url'] ??
            site['ssl_url'] ??
            site['url'] ??
            '')
        .toString();
    return DeployResult(url, 'netlify', projectId: siteId);
  }

  String _slugify(String name) {
    final clean = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (clean.isEmpty) return 'cubiclm-app';
    return clean.length <= 48 ? clean : clean.substring(0, 48);
  }
}
