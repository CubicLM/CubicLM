part of '../../text_processing_toolkit_service.dart';

/// Email Normalizer — tool implementation (email-normalizer).

TptResult _tptEmailNormalizer(Map<String, dynamic> v) {
  final raw = _s(v, 'input').trim();
  if (raw.isEmpty) throw ArgumentError('Enter an email address.');
  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(raw)) {
    throw ArgumentError('Invalid email address.');
  }
  final at = raw.lastIndexOf('@');
  final localRaw = raw.substring(0, at);
  final domainRaw = raw.substring(at + 1);
  final local = localRaw.toLowerCase();
  final domain = domainRaw.toLowerCase();
  final notes = <String>[];
  if (localRaw != local) notes.add('lowercased local part');
  if (domainRaw != domain) notes.add('lowercased domain');

  String provider = 'Generic';
  var normLocal = local;
  var normDomain = domain;
  if (domain == 'gmail.com' || domain == 'googlemail.com') {
    provider = 'Gmail';
    normDomain = 'gmail.com';
    if (local.contains('.')) {
      normLocal = normLocal.replaceAll('.', '');
      notes.add('removed dots from Gmail username');
    }
    final plus = normLocal.indexOf('+');
    if (plus >= 0) {
      normLocal = normLocal.substring(0, plus);
      notes.add('removed +tag alias');
    }
    if (domain == 'googlemail.com') notes.add('mapped googlemail.com to gmail.com');
  } else if (const ['outlook.com', 'hotmail.com', 'live.com', 'msn.com'].contains(domain)) {
    provider = 'Microsoft';
    final plus = normLocal.indexOf('+');
    if (plus >= 0) {
      normLocal = normLocal.substring(0, plus);
      notes.add('removed +tag alias');
    }
  } else if (domain == 'yahoo.com') {
    provider = 'Yahoo';
    final dash = normLocal.indexOf('-');
    if (dash >= 0) {
      normLocal = normLocal.substring(0, dash);
      notes.add('removed -tag alias');
    }
  } else if (domain == 'proton.me' || domain == 'protonmail.com') {
    provider = 'Proton Mail';
    final plus = normLocal.indexOf('+');
    if (plus >= 0) {
      normLocal = normLocal.substring(0, plus);
      notes.add('removed +tag alias');
    }
  }
  final normalized = '$local@$domain';
  final canonical = '$normLocal@$normDomain';
  final sb = StringBuffer();
  sb.writeln('Original:   $raw');
  sb.writeln('Normalized: $normalized');
  sb.writeln('Canonical:  $canonical');
  sb.writeln('Local part: $local');
  sb.writeln('Domain:     $domain');
  sb.writeln('Provider:   $provider');
  sb.writeln('Changes:    ${notes.isEmpty ? 'none (already normalized)' : notes.join(', ')}');
  return TptResult(
    output: sb.toString().trimRight(),
    detail: notes.isEmpty ? 'Email was already normalized.' : 'Email normalized (${notes.length} change${notes.length == 1 ? '' : 's'}).',
    meta: {'normalized': normalized, 'canonical': canonical},
  );
}

// ── Tailwind cheatsheet ────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsEmailNormalizer() => [
        _txt('input', 'Email address', def: 'User.Name+spam@gmail.com'),
      ];
