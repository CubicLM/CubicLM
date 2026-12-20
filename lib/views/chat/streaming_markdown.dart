/// Paragraph-boundary split for streaming markdown.
///
/// Streaming answers re-render on every token batch; parsing the whole
/// answer as markdown each time is O(n^2) over a long reply. Splitting at
/// the last paragraph boundary lets the completed prefix be rendered once
/// (cached widget) while only the short tail paragraph re-parses per tick.
///
/// The split is only taken when the completed prefix has balanced code
/// fences: a boundary inside an open fence would break both halves.
library;

/// Splits [answer] into a completed markdown prefix (ending just after a
/// blank line) and the still-streaming tail paragraph. Returns an empty
/// [completed] when no safe boundary exists yet (short/single-paragraph
/// answers keep the existing whole-answer rendering).
({String completed, String tail}) splitStreamingMarkdown(String answer) {
  const minCompleted = 200;
  if (answer.length < minCompleted) {
    return (completed: '', tail: answer);
  }
  // Walk paragraph boundaries from the end; first one whose prefix has an
  // even ``` count (balanced fences) wins. Bounded scan: at most the last
  // few boundaries are worth checking — older ones only help if every
  // newer boundary sits inside a fence.
  var idx = answer.length;
  var checked = 0;
  while (checked < 10) {
    idx = answer.lastIndexOf('\n\n', idx - 1);
    if (idx < 0) break;
    final end = idx + 2; // include the blank line in the completed part
    if (end >= minCompleted) {
      var fences = 0;
      var from = 0;
      while (true) {
        final hit = answer.indexOf('```', from);
        if (hit < 0 || hit >= end) break;
        fences++;
        from = hit + 3;
      }
      if (fences.isEven) {
        return (
          completed: answer.substring(0, end),
          tail: answer.substring(end),
        );
      }
    }
    checked++;
    if (idx == 0) break;
  }
  return (completed: '', tail: answer);
}
