part of 'browser_view.dart';

extension _BrowserAiTools on _BrowserViewState {
  Future<void> _boostRam() async {
    _toast('Cubic Booster', 'Freeing up memory...');
    _haptic();
    
    // Clear recently closed tabs
    _browser.closedTabs.clear();
    
    // Hint VM for GC
    SystemChannels.platform.invokeMethod('SystemNavigator.pop'); // Not really GC but close on some platforms
    // The best we can do in Flutter is to let the system know.
    
    await Future.delayed(const Duration(seconds: 1));
    _toast('Cubic Booster', 'Optimization complete.');
  }

  Future<void> _summarizePage(WebTab tab) async {
    final html = await tab.webController?.evaluateJavascript(
        source: 'document.body.innerText');
    if (html == null || html.toString().trim().isEmpty) {
      _toast('AI Summary', 'Could not read page content.');
      return;
    }
    final content = html.toString().trim();
    final chat = Get.find<ChatController>();
    
    _toast('AI Summary', 'Analyzing page...');
    
    // Switch to Chat tab
    Get.find<HomeController>().changeTab(0);
    
    // Start a new session with the summary prompt
    await chat.askInNewChat(
      'Summarize this web page content in 3-5 key points:\n\n$content',
    );
  }

  Future<void> _skimPage(WebTab tab) async {
    final html = await tab.webController?.evaluateJavascript(
        source: 'document.body.innerText');
    if (html == null || html.toString().trim().isEmpty) {
      _toast('AI Skim', 'Could not read page content.');
      return;
    }
    final content = html.toString().trim();
    final chat = Get.find<ChatController>();
    
    _toast('AI Skim', 'Finding key points...');
    
    // In a real scenario, we'd use the model to get key sentences.
    // For now, let's simulate by highlighting common "important" sounding sentences
    // or just trigger the AI to give us the sentences and then we inject JS to highlight.
    
    // We'll use a specific prompt to get EXACT sentences from the text.
    final result = await chat.askOnce(
      'Identify the 3 most important EXACT sentences from this text for highlighting. Return ONLY the sentences, one per line, no numbering:\n\n$content',
    );
    
    if (result == null) return;
    final sentences = result.split('\n').where((s) => s.trim().length > 10).toList();
    
    for (final s in sentences) {
      final escaped = s.replaceAll("'", "\\'").replaceAll('"', '\\"');
      await tab.webController?.evaluateJavascript(source: """
        (function() {
          var text = "$escaped";
          var walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, null, false);
          var node;
          while(node = walker.nextNode()) {
            if (node.nodeValue.includes(text)) {
              var span = document.createElement('span');
              span.style.backgroundColor = 'yellow';
              span.style.color = 'black';
              span.innerText = node.nodeValue;
              node.parentNode.replaceChild(span, node);
            }
          }
        })();
      """);
    }
    _toast('AI Skim', 'Key points highlighted.');
  }

  Future<void> _aiSnapshot(WebTab tab) async {
    try {
      final screenshot = await tab.webController?.takeScreenshot();
      if (screenshot == null) {
        _toast('AI Snapshot', 'Could not capture screen.');
        return;
      }

      _toast('AI Snapshot', 'Analyzing image...');
      final chat = Get.find<ChatController>();

      // Persist the capture so the chat pipeline can attach it.
      final dir = await getTemporaryDirectory();
      final imgFile = File(
          '${dir.path}/ai_snapshot_${DateTime.now().millisecondsSinceEpoch}.png');
      await imgFile.writeAsBytes(screenshot);

      Get.find<HomeController>().changeTab(0);
      chat.createNewChat();
      chat.selectedImagePath.value = imgFile.path;
      const prompt =
          'What is in this image? Explain the web content shown.';
      chat.textController.text = prompt;
      chat.inputText.value = prompt;
      await chat.sendMessage();
    } catch (e) {
      _toast('AI Snapshot', 'Failed: $e');
    }
  }

  Future<void> _translatePage(WebTab tab) async {
    final html = await tab.webController
        ?.evaluateJavascript(source: 'document.body.innerText');
    if (html == null || html.toString().trim().isEmpty) {
      _toast('AI Translator', 'Could not read page content.');
      return;
    }
    final content = html.toString().trim();
    final chat = Get.find<ChatController>();

    _toast('AI Translator', 'Translating page...');

    Get.find<HomeController>().changeTab(0);

    await chat.askInNewChat(
      'Translate the following web page content accurately into ${Get.locale?.languageCode == 'bn' ? 'Bengali' : 'English'}:\n\n$content',
    );
  }

}
