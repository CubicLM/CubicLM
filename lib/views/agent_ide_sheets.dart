/// System prompt, asset browser, brand identity, voice, scrolling.
///
/// Split from `agent_ide_view.dart` - behavior is unchanged.
/// Contains: _showSystemPromptSheet(), _showAssetBrowser(), _showBrandIdentitySheet(), _scrollToBottom()
///   _toggleVoice()
part of 'agent_ide_view.dart';

extension _AgentIdeSheets on _AgentIdeViewState {
  void _showSystemPromptSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ctrl = TextEditingController(text: c.brandIdentity['systemPrompt'] ?? '');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surface : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('builder_edit_instructions'.tr,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),
                TextField(
                  controller: ctrl,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    hintText:
                        'e.g. You are a senior React developer focused on performance...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Dt.accent),
                    onPressed: () {
                      c.brandIdentity['systemPrompt'] = ctrl.text.trim();
                      Navigator.pop(sheetCtx);
                      AppSnackbar.showTop('Settings Saved',
                          'AI personality updated for this project.');
                    },
                    child: Text('common_save'.tr),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(ctrl.dispose);
  }



  void _showAssetBrowser(BuildContext context, bool isDark) {
    Get.dialog(
      AlertDialog(
        title: Text('builder_project_gallery'.tr),
        content: SizedBox(
          width: 600,
          height: 400,
          child: DefaultTabController(
            length: 2,
            child: Column(
              children: [
                const TabBar(
                  tabs: [
                    Tab(icon: Icon(LucideIcons.sparkles), text: 'Icons'),
                    Tab(icon: Icon(LucideIcons.type), text: 'Fonts'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      // Icons Grid
                      GridView.builder(
                        padding: const EdgeInsets.all(16),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 5,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                        itemCount: AssetsData.lucideIcons.length,
                        itemBuilder: (context, i) {
                          final name = AssetsData.lucideIcons[i];
                          return InkWell(
                            onTap: () {
                              _askCtrl.text += ' icon:$name ';
                              Get.back();
                              _askFocus.requestFocus();
                            },
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(LucideIcons.sparkles, size: 20),
                                const SizedBox(height: 4),
                                Text(name, style: const TextStyle(fontSize: 8), overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          );
                        },
                      ),
                      // Fonts List
                      ListView.builder(
                        itemCount: AssetsData.googleFonts.length,
                        itemBuilder: (context, i) {
                          final name = AssetsData.googleFonts[i];
                          return ListTile(
                            title: Text(name, style: GoogleFonts.getFont(name)),
                            onTap: () {
                              _askCtrl.text += ' font:$name ';
                              Get.back();
                              _askFocus.requestFocus();
                            },
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showBrandIdentitySheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryCtrl = TextEditingController(text: c.brandIdentity['primaryColor'] ?? '#3B82F6');
    final fontCtrl = TextEditingController(text: c.brandIdentity['font'] ?? 'Inter');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surface : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Brand Identity',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Text('Define your brand styles to keep the AI consistent.',
                    style: TextStyle(color: Colors.grey)),
                const SizedBox(height: 24),
                TextField(
                  controller: primaryCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Primary Color (Hex or Name)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: fontCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Global Font Family',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Dt.accent),
                    onPressed: () {
                      c.brandIdentity['primaryColor'] = primaryCtrl.text.trim();
                      c.brandIdentity['font'] = fontCtrl.text.trim();
                      Navigator.pop(sheetCtx);
                      AppSnackbar.showTop('Brand Updated',
                          'AI will now follow these styles.');
                    },
                    child: const Text('Save Brand'),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(() {
      primaryCtrl.dispose();
      fontCtrl.dispose();
    });
  }

  // _chatFollow lives on the state class (agent_ide_view.dart) so
  // the pane build can read it. Auto-scroll pauses while the user
  // reads history above the fold; "Jump to latest" resumes follow.
  void _scrollToBottom() {
    if (!_chatFollow || _chatJumping) return;
    Future.delayed(const Duration(milliseconds: 100), () {
      if (!mounted || !_chatFollow || _chatJumping) return;
      if (_chatScroll.hasClients) {
        // Synchronous landing FIRST (animateTo alone was observed
        // to no-op on device when a competing tick cancelled it),
        // then a short settle animation for smoothness.
        _chatScroll.jumpTo(_chatScroll.position.maxScrollExtent);
        unawaited(_chatScroll.animateTo(
          _chatScroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
        ));
      }
    });
  }

  /// Jump to the newest message and re-enable follow. Guarded while
  /// a jump is already animating (repeat taps are no-ops), and
  /// settled with a post-frame correction: briefly forcing
  /// `_chatAtBottomRx` hides the pill immediately, and a second
  /// jumpTo lands exactly on the (possibly grown) bottom.
  ///
  /// Robustness notes (device-verified failure modes):
  ///  - The pill tap NEVER early-returns on optimistic state:
  ///    `_chatAtBottomRx` is set true first (pill hides), the guard
  ///    only blocks re-entry while THIS jump animates, and the
  ///    second jumpTo corrections run even if animateTo throws.
  ///  - animateTo is awaited only for sequencing; errors are
  ///    swallowed and the synchronous jumpTo still runs.
  Future<void> _jumpToLatest() async {
    // Optimistic pill hide first (Rx rebuilds the pill instantly).
    // Synchronous jumpTo FIRST: animateTo can be cancelled instantly
    // by a competing auto-scroll tick on device (observed failure:
    // pill stays, list doesn't move). jumpTo lands immediately and
    // deterministically; animateTo after it is just a settle.
    //
    // Token: every tap bumps _chatJumpSeq. The post-frame correction
    // only runs for the LATEST tap, so a stale correction can't yank
    // the list after the user scrolled up again to read.
    _chatFollow = true;
    _chatAtBottom = true;
    final seq = ++_chatJumpSeq;
    if (_chatJumping) return;
    _chatJumping = true;
    try {
      if (_chatScroll.hasClients) {
        _chatScroll.jumpTo(_chatScroll.position.maxScrollExtent);
        try {
          await _chatScroll.animateTo(
            _chatScroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
          );
        } catch (_) {
          // Cancelled by a user fling — fall through to correction.
        }
        if (!mounted || seq != _chatJumpSeq || !_chatFollow) return;
        // Next frame: layout (streaming steps) may have grown the
        // extent mid-animation. Synchronous jumpTo — no await.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || seq != _chatJumpSeq || !_chatFollow) return;
          if (!_chatScroll.hasClients) return;
          _chatScroll.jumpTo(_chatScroll.position.maxScrollExtent);
        });
      }
    } catch (_) {
      // follow stays on so the next worker tick re-lands at bottom.
    } finally {
      if (seq == _chatJumpSeq) _chatJumping = false;
    }
  }


  void _toggleVoice() async {
    if (_isListening) {
      await _speech.stop();
      if (!mounted) return;
      _refresh(() => _isListening = false);
    } else {
      final available = await _speech.initialize();
      if (!mounted) return;
      if (available) {
        _voiceBaseText = _askCtrl.text;
        _refresh(() => _isListening = true);
        _speech.listen(onResult: (result) {
          if (!mounted) return;
          final spoken = result.recognizedWords.trim();
          final base = _voiceBaseText;
          final sep =
              base.isEmpty || base.endsWith(' ') || base.endsWith('\n')
                  ? ''
                  : ' ';
          final next = spoken.isEmpty ? base : '$base$sep$spoken';
          _askCtrl.value = TextEditingValue(
            text: next,
            selection: TextSelection.collapsed(offset: next.length),
          );
          if (result.finalResult) {
            _refresh(() => _isListening = false);
          }
        });
      } else {
        AppSnackbar.showTop('Error', 'Speech recognition unavailable');
      }
    }
  }

}
