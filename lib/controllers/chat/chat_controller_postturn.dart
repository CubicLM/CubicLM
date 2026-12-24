part of '../chat_controller.dart';

extension ChatControllerPostTurn on ChatController {
  /// Learns durable user facts from a user turn into ROM-backed
  /// MemoryService — model-free heuristics (no extra generation, safe
  /// on 1GB-RAM devices). Deduplicates both ways, max 2 per turn.
  /// Review/delete anytime on the Memory page.
  Future<void> _extractMemories(String userMsg, String aiMsg) async {
    try {
      if (!Get.isRegistered<MemoryService>()) return;
      final mem = Get.find<MemoryService>();
      if (!mem.isEnabled.value) return;
      final cands = extractFacts(userMsg);
      if (cands.isEmpty) return;
      final existing =
          mem.getAllMemories().map((e) => e.toLowerCase()).toList();
      var added = 0;
      for (final c in cands) {
        if (added >= 2) break;
        final lc = c.toLowerCase();
        if (existing.any((e) => e.contains(lc) || lc.contains(e))) {
          continue;
        }
        await mem.replaceTopic(factTopic(c), c);
        existing.add(lc);
        added++;
      }
    } catch (_) {}
  }

}
