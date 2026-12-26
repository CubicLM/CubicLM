part of '../../text_processing_toolkit_service.dart';

/// PDF Signature Checker — tool implementation (pdf-signature-checker).

TptResult _secPdfSignature(Map<String, dynamic> v) {
  final file = _requireFile(v, 'file', label: 'PDF file');
  final bytes = file.bytes;
  final text = latin1.decode(bytes);
  final issues = <String>[];
  final isPdf = bytes.length >= 5 && utf8.decode(bytes.sublist(0, 5), allowMalformed: true) == '%PDF-';
  if (!isPdf) issues.add('File does not start with a %PDF- header.');
  final hasByteRange = text.contains('/ByteRange');
  final hasContents = RegExp(r'/Contents\s*<' ).hasMatch(text) || text.contains('/Contents');
  final sigFilter = RegExp(r'/Filter\s*/(\w+)').allMatches(text).map((m) => m[0]!).toList();
  final subFilter = RegExp(r'/SubFilter\s*/(\w+)').allMatches(text).map((m) => m[0]!).toList();
  final hasPerms = text.contains('/Perms');
  final hasDSS = text.contains('/DSS') || text.contains('/VRI');
  final hasDocMDP = text.contains('/DocMDP');
  final hasUR3 = text.contains('/UR3') || text.contains('/UR');
  final signed = isPdf && hasByteRange && hasContents;
  var pages = -1;
  try {
    final doc = sf.PdfDocument(inputBytes: bytes);
    try {
      pages = doc.pages.count;
    } finally {
      doc.dispose();
    }
  } catch (_) {
    issues.add('Could not parse the PDF document structure (it may be encrypted or truncated).');
  }
  final sb = StringBuffer();
  sb.writeln('PDF SIGNATURE REPORT — ${file.name}');
  sb.writeln('─' * 56);
  sb.writeln('File size:        ${bytes.length} bytes');
  if (pages >= 0) sb.writeln('Pages:            $pages');
  sb.writeln('PDF header:       ${isPdf ? 'OK' : 'MISSING'}');
  sb.writeln('/ByteRange:       ${hasByteRange ? 'present' : 'absent'}');
  sb.writeln('/Contents (sig):  ${hasContents ? 'present' : 'absent'}');
  sb.writeln('Signature filter: ${sigFilter.isEmpty ? '—' : sigFilter.join(', ')}');
  sb.writeln('SubFilter:        ${subFilter.isEmpty ? '—' : subFilter.join(', ')}');
  sb.writeln('DocMDP (certify): ${hasDocMDP ? 'present' : 'absent'}');
  sb.writeln('Perms dictionary: ${hasPerms ? 'present' : 'absent'}');
  sb.writeln('DSS / VRI (LTV):  ${hasDSS ? 'present' : 'absent'}');
  sb.writeln('Usage rights:     ${hasUR3 ? 'present' : 'absent'}');
  sb.writeln('');
  sb.writeln('Verdict: ${signed ? 'DIGITALLY SIGNED (signature dictionary detected)' : 'NO VALID SIGNATURE DICTIONARY FOUND'}');
  if (issues.isNotEmpty) {
    sb.writeln('');
    sb.writeln('Notes:');
    for (final i in issues) {
      sb.writeln('  • $i');
    }
  }
  sb.writeln('');
  sb.writeln('Note: presence of a signature dictionary does not prove the signature is cryptographically valid or trusted — verify the certificate chain in a dedicated validator.');
  return TptResult(
    output: sb.toString().trimRight(),
    detail: signed
        ? 'PDF appears to carry a digital signature.'
        : 'No digital signature dictionary detected.',
    meta: {'signed': signed, 'byteRange': hasByteRange, 'pages': pages},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsPdfSignatureChecker() => [
        _file('file', 'PDF file'),
      ];
