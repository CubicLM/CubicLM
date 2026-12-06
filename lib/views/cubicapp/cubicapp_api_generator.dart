/// CubicApp API Generator — Convert JSON response payloads into Kotlin Data Classes & Retrofit Interface.
library;

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class CubicAppApiGeneratorSheet extends StatefulWidget {
  final ValueChanged<Map<String, String>> onApiGenerated;

  const CubicAppApiGeneratorSheet({
    super.key,
    required this.onApiGenerated,
  });

  @override
  State<CubicAppApiGeneratorSheet> createState() =>
      _CubicAppApiGeneratorSheetState();
}

class _CubicAppApiGeneratorSheetState
    extends State<CubicAppApiGeneratorSheet> {
  final _modelNameCtrl = TextEditingController(text: 'UserResponse');
  final _jsonCtrl = TextEditingController(
    text: '{\n  "id": 1,\n  "name": "John Doe",\n  "email": "john@example.com",\n  "is_active": true\n}',
  );

  @override
  void dispose() {
    _modelNameCtrl.dispose();
    _jsonCtrl.dispose();
    super.dispose();
  }

  String _inferKotlinType(dynamic value) {
    if (value is int) return 'Int';
    if (value is double) return 'Double';
    if (value is bool) return 'Boolean';
    if (value is List) return 'List<String>';
    return 'String';
  }

  String _generateDataClass(String className, Map<String, dynamic> jsonMap) {
    final fields = StringBuffer();
    jsonMap.forEach((key, value) {
      final type = _inferKotlinType(value);
      fields.writeln('    @SerializedName("$key") val $key: $type,');
    });

    return '''package com.cubicapp.generated.network

import com.google.gson.annotations.SerializedName

data class $className(
$fields)
''';
  }

  String _generateRetrofitService(String className) {
    final serviceName = '${className.replaceAll('Response', '')}ApiService';
    return '''package com.cubicapp.generated.network

import retrofit2.http.GET
import retrofit2.http.Path

interface $serviceName {
    @GET("api/v1/data")
    suspend fun getData(): List<$className>

    @GET("api/v1/data/{id}")
    suspend fun getItemById(@Path("id") id: Int): $className
}
''';
  }

  void _generateAndApply() {
    final name = _modelNameCtrl.text.trim();
    final jsonText = _jsonCtrl.text.trim();
    if (name.isEmpty || jsonText.isEmpty) return;

    try {
      final decoded = json.decode(jsonText);
      final map = decoded is Map<String, dynamic>
          ? decoded
          : (decoded is List && decoded.isNotEmpty
              ? decoded.first as Map<String, dynamic>
              : <String, dynamic>{});

      final dataClassCode = _generateDataClass(name, map);
      final apiServiceCode = _generateRetrofitService(name);

      final files = <String, String>{};
      files['app/src/main/java/com/cubicapp/generated/network/$name.kt'] =
          dataClassCode;
      files['app/src/main/java/com/cubicapp/generated/network/${name.replaceAll('Response', '')}ApiService.kt'] =
          apiServiceCode;

      widget.onApiGenerated(files);
      Navigator.pop(context);
      AppSnackbar.showTop('API Code Generated',
          'Added $name.kt and Retrofit Service to project!');
    } catch (e) {
      AppSnackbar.showTop('Invalid JSON', 'Error parsing JSON payload: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      height: MediaQuery.of(context).size.height * 0.8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.globe, color: Dt.accent, size: 22),
              const SizedBox(width: 10),
              Text(
                'JSON to Retrofit API Converter',
                style: GoogleFonts.syne(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _modelNameCtrl,
            decoration: const InputDecoration(
              labelText: 'Target Kotlin Data Class Name',
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Paste sample JSON response:',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: TextField(
              controller: _jsonCtrl,
              maxLines: null,
              expands: true,
              style: GoogleFonts.firaCode(fontSize: 12),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: '{\n  "status": "success"\n}',
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(LucideIcons.code),
              label: const Text('Generate Kotlin Model & Retrofit Service'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                backgroundColor: Dt.accent,
                foregroundColor: Colors.white,
              ),
              onPressed: _generateAndApply,
            ),
          ),
        ],
      ),
    );
  }
}
