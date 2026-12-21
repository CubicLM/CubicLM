part of '../agent_runner_controller.dart';

extension AgentRunnerAttachments on AgentRunnerController {
  /// Toggle speech recognition; recognized words land in [prompt].
  Future<void> toggleListening() async {
    try {
      if (isListening.value) {
        await _speech.stop();
        isListening.value = false;
        return;
      }
      if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
        var mic = await Permission.microphone.status;
        if (!mic.isGranted) {
          mic = await Permission.microphone.request();
        }
        if (!mic.isGranted) return;
      }
      if (!sttAvailable.value) {
        try {
          sttAvailable.value = await _speech.initialize();
        } catch (_) {
          sttAvailable.value = false;
        }
        if (!sttAvailable.value) {
          AppSnackbar.showTop('Voice Input Unavailable',
              'Speech recognition is not available on this device.');
          return;
        }
      }
      await _speech.listen(
        onResult: (result) {
          prompt.value = result.recognizedWords;
        },
        listenOptions: stt.SpeechListenOptions(
          listenFor: const Duration(seconds: 60),
          pauseFor: const Duration(seconds: 4),
          localeId: _sttLocaleId(),
        ),
      );
      isListening.value = true;
    } catch (_) {
      isListening.value = false;
    }
  }

  String _sttLocaleId() {
    var code = 'en';
    try {
      if (Get.isRegistered<SettingsController>()) {
        code = Get.find<SettingsController>().locale.value.code;
      }
    } catch (_) {}
    const map = {
      'bn': 'bn-BD', 'hi': 'hi-IN', 'ar': 'ar-SA', 'zh': 'zh-CN',
      'es': 'es-ES', 'fr': 'fr-FR', 'ja': 'ja-JP', 'ko': 'ko-KR',
      'pt': 'pt-BR', 'de': 'de-DE', 'tr': 'tr-TR', 'id': 'id-ID',
      'ru': 'ru-RU', 'ur': 'ur-PK',
    };
    return map[code] ?? 'en-US';
  }

  bool get hasAttachment =>
      selectedFileName.value != null || selectedImagePath.value != null;

  Future<void> pickImage() async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (file != null) {
        await handleFile(file.path, file.name);
      }
    } catch (e) {
      AppSnackbar.showTop('Image Pick Failed', 'Could not pick an image.');
    }
  }

  Future<void> takePhoto() async {
    if (!kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      AppSnackbar.showTop('Camera Unavailable',
          'Photo capture needs the Android app — pick an image instead.');
      return;
    }
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (file != null) {
        await handleFile(file.path, file.name);
      }
    } catch (e) {
      AppSnackbar.showTop('Camera Failed', 'Could not capture a photo.');
    }
  }

  Future<void> pickFile() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: [
          'png', 'jpg', 'jpeg', 'webp', 'gif', 'heic',
          'txt', 'md', 'json', 'csv', 'log', 'yaml', 'yml', 'xml',
          'pdf', 'docx', 'pptx', 'xlsx', 'odt', 'ods', 'odp',
          'dart', 'kt', 'java', 'js', 'ts', 'py',
          'c', 'cpp', 'h', 'hpp', 'go', 'rs', 'rb', 'php', 'html', 'css',
        ],
        withData: kIsWeb,
      );
      if (result == null) return;
      final file = result.files.single;
      if (file.path == null) return;
      await handleFile(file.path!, file.name,
          size: file.size, bytes: file.bytes);
    } catch (e) {
      AppSnackbar.showTop('File Pick Failed', '$e');
    }
  }

  /// Route a picked file: images become vision attachments, text/code
  /// files are extracted and appended to the run prompt.
  Future<void> handleFile(String path, String name,
      {int? size, Uint8List? bytes}) async {
    try {
      final extension = name.split('.').last.toLowerCase();
      const imageExt = ['png', 'jpg', 'jpeg', 'webp', 'gif', 'heic'];
      if (imageExt.contains(extension)) {
        selectedImagePath.value = path;
        selectedImageBase64.value =
            (kIsWeb && bytes != null) ? base64Encode(bytes) : null;
        selectedFileName.value = name;
        selectedFileType.value = 'image';
        selectedFileSize.value = size ?? await File(path).length();
        selectedFileContent.value = null;
        return;
      }
      selectedFileName.value = name;
      selectedFileType.value = extension;
      selectedFileSize.value = size ?? await File(path).length();
      selectedFileContent.value = 'Extracting text…';
      String extracted;
      if (const {'docx', 'xlsx', 'odt', 'ods', 'odp'}.contains(extension)) {
        final docBytes = await File(path).readAsBytes();
        final doc = await OfficeIO.read(DocFile(name: name, bytes: docBytes));
        extracted = doc.toPlainText();
      } else {
        extracted =
            await DocumentExtractorService.extractText(path, extension);
      }
      if (extracted.trim().isEmpty) {
        AppSnackbar.showTop('No readable text',
            'Could not extract text from $name — it may be a scanned-image document.');
      }
      // Keep the original inside the open project so the agent can
      // read it fully with read_document (the prompt excerpt below
      // is capped, which would truncate long documents).
      final pid2 = projectId.value;
      final ws2 = _ws;
      if (pid2 != null && pid2.isNotEmpty && ws2 != null) {
        try {
          final dir = await ws2.dirFor(pid2);
          var safeName = name
              .replaceAll('\\', '/')
              .split('/')
              .last
              .replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_');
          if (safeName.isEmpty || safeName == '.' || safeName == '..') {
            safeName = 'attachment.$extension';
          }
          var dest = '${dir.path}/$safeName';
          final srcAbs = File(path).absolute.path.replaceAll('\\', '/');
          var n = 2;
          while (await File(dest).exists() && dest != srcAbs) {
            final dot = safeName.lastIndexOf('.');
            final stem =
                dot > 0 ? safeName.substring(0, dot) : safeName;
            final extPart = dot > 0 ? safeName.substring(dot) : '';
            dest = '${dir.path}/$stem-$n$extPart';
            n++;
            if (n > 20) break;
          }
          if (dest != srcAbs) {
            await File(path).copy(dest);
            await refreshFiles();
            extracted =
                '[Saved into this workspace as "$safeName" — use the read_document tool on "$safeName" to read the full document beyond this excerpt.]\n$extracted';
          }
        } catch (_) {}
      }
      selectedFileContent.value = extracted;
    } catch (e) {
      AppSnackbar.showTop('File Failed', '$e');
    }
  }

  void clearImage() {
    selectedImagePath.value = null;
    selectedImageBase64.value = null;
    if (selectedFileType.value == 'image') clearFile();
  }

  void clearFile() {
    selectedFileName.value = null;
    selectedFileType.value = null;
    selectedFileSize.value = 0;
    selectedFileContent.value = null;
    selectedImagePath.value = null;
    selectedImageBase64.value = null;
  }

  void clearAttachments() {
    selectedImagePath.value = null;
    selectedImageBase64.value = null;
    selectedFileName.value = null;
    selectedFileType.value = null;
    selectedFileSize.value = 0;
    selectedFileContent.value = null;
  }

  /// Probe speech availability at startup so the mic button shows when
  /// the engine can listen (chat-composer parity).
  Future<void> _initStt() async {
    try {
      if (!kIsWeb && (Platform.isWindows || Platform.isLinux)) return;
      sttAvailable.value = await _speech.initialize();
    } catch (_) {
      sttAvailable.value = false;
    }
  }

  /// Keep the agent's local/cloud toggle in sync with the global
}
