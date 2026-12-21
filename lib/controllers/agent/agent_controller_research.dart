/// Live web research for CubicWeb Builder (no database, no API key).
///
/// Before a classic (non-agent) build, optionally search the web
/// and read the top pages, then ground the generation prompt in
/// real, cited sources. Each search/fetch becomes its own framed
/// activity step in Chat (expandable output, tap source to open in
/// the built-in Browser). Agent mode already has `web_search` /
/// `fetch_url` tools via AgentRunner — this file covers the classic
/// path so research works regardless of agent mode.
part of '../agent_controller.dart';

extension AgentControllerResearch on AgentController {
  /// Search + read top pages for [topic]. Returns a compact,
  /// cited digest for the prompt, or '' when research is off,
  /// offline, or yields nothing. Never throws; respects pause/stop.
  Future<String> collectResearch(String topic) async {
    if (!webResearch.value || topic.trim().isEmpty) return '';
    final t = topic.trim();
    stepWorking('Researching live sources: $t');
    try {
      final searchTool = WebSearchTool();
      final result = await searchTool.execute(
        {'query': t, 'max_results': 5},
        const ToolContext(workspacePath: '', approve: _allowAll),
      );
      if (!result.success || result.output.trim().isEmpty) {
        step('error', 'Web search returned nothing — continuing without it');
        return '';
      }
      final hits = parseDuckResults(result.output, 5);
      // The tool output is a formatted list; pull URLs from it so we
      // stay decoupled from its exact formatting.
      final urls = RegExp(r'https?://[^\s)]+')
          .allMatches(result.output)
          .map((m) => m.group(0)!)
          .toSet()
          .toList();
      step('terminal', 'web_search · $t',
          detail: result.output.length > 4000
              ? '${result.output.substring(0, 4000)}…'
              : result.output);
      if (urls.isEmpty) {
        return 'WEB RESEARCH (search snippets):\n${result.output}';
      }
      final fetchTool = FetchUrlTool();
      final pages = <String>[];
      var fetched = 0;
      for (final url in urls) {
        if (fetched >= 2 || _cancelled) break;
        await _waitIfPaused();
        if (_cancelled) break;
        final r = await fetchTool.execute(
          {'url': url, 'max_chars': 6000},
          const ToolContext(workspacePath: '', approve: _allowAll),
        );
        if (!r.success) continue;
        fetched++;
        pages.add('--- $url ---\n${r.output}');
        step('terminal', 'fetch_url · $url',
            detail: r.output.length > 4000
                ? '${r.output.substring(0, 4000)}…'
                : r.output);
      }
      if (hits.isNotEmpty) {
        step('phase',
            'Read ${pages.length} live source(s): ${hits.take(2).map((h) => h.title).join(', ')}');
      }
      final buf = StringBuffer()
        ..writeln('LIVE WEB RESEARCH for "$t" (use these facts; cite '
            'versions/URLs when relevant, do not invent):')
        ..writeln('Search results:')
        ..writeln(result.output);
      if (pages.isNotEmpty) {
        buf
          ..writeln()
          ..writeln('Full page extracts:')
          ..writeln(pages.join('\n\n'));
      }
      var digest = buf.toString();
      if (digest.length > 18000) digest = digest.substring(0, 18000);
      return digest;
    } catch (e) {
      step('error', 'Research skipped: $e');
      return '';
    }
  }

  static Future<bool> _allowAll(String _, Map<String, dynamic> __) async => true;
}
