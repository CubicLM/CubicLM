part of '../../text_processing_toolkit_service.dart';

/// IBAN Validator — tool implementation (iban-validator).

const Map<String, int> _netIbanLengths = {
  'AL': 28, 'AD': 24, 'AT': 20, 'AZ': 28, 'BH': 22, 'BY': 28, 'BE': 16,
  'BA': 20, 'BR': 29, 'BG': 22, 'CR': 22, 'HR': 21, 'CY': 28, 'CZ': 24,
  'DK': 18, 'DO': 28, 'EG': 29, 'SV': 28, 'EE': 20, 'FO': 18, 'FI': 18,
  'FR': 27, 'GE': 22, 'DE': 22, 'GI': 23, 'GB': 22, 'GR': 27, 'GL': 18,
  'GT': 28, 'HU': 28, 'IS': 26, 'IQ': 23, 'IE': 22, 'IL': 23, 'IT': 27,
  'JO': 30, 'KZ': 20, 'XK': 20, 'KW': 30, 'LV': 21, 'LB': 28, 'LI': 21,
  'LT': 20, 'LU': 20, 'MT': 31, 'MR': 27, 'MU': 30, 'MD': 24, 'MC': 27,
  'ME': 22, 'NL': 18, 'MK': 19, 'NO': 15, 'PK': 24, 'PS': 29, 'PL': 28,
  'PT': 25, 'QA': 29, 'RO': 24, 'LC': 32, 'SM': 27, 'ST': 25, 'SA': 24,
  'RS': 22, 'SC': 31, 'SK': 24, 'SI': 19, 'ES': 24, 'SD': 18, 'SE': 24,
  'CH': 21, 'TL': 23, 'TN': 24, 'TR': 26, 'UA': 29, 'AE': 23, 'VG': 24,
  'DZ': 24, 'AO': 25, 'BF': 27, 'BJ': 28, 'BI': 26, 'CM': 27, 'CV': 25,
  'TD': 27, 'CF': 27, 'KM': 27, 'CG': 27, 'CI': 28, 'DJ': 27, 'GA': 27,
  'GN': 28, 'GW': 25, 'MG': 27, 'ML': 28, 'MA': 28, 'MZ': 25, 'SN': 28,
  'TG': 28,
};

String _netIbanNumeric(String iban) {
  final sb = StringBuffer();
  for (final cp in iban.codeUnits) {
    if (cp >= 48 && cp <= 57) {
      sb.writeCharCode(cp);
    } else if (cp >= 65 && cp <= 90) {
      sb.write(cp - 55);
    }
  }
  return sb.toString();
}

bool _netMod97(String numeric) {
  var remainder = 0;
  for (var i = 0; i < numeric.length; i += 7) {
    final end = math.min(i + 7, numeric.length);
    final chunk = (remainder.toString() + numeric.substring(i, end));
    remainder = int.parse(chunk) % 97;
  }
  return remainder == 1;
}

TptResult _netIbanValidator(Map<String, dynamic> v) {
  final raw = _s(v, 'input', 'DE89370400440532013000').trim();
  final compact = raw.replaceAll(RegExp(r'\s+'), '').toUpperCase();
  final errors = <String>[];
  if (compact.isEmpty || !RegExp(r'^[A-Z0-9]+$').hasMatch(compact)) {
    errors.add('IBAN may only contain letters and digits.');
  }
  if (compact.length < 15 || compact.length > 34) {
    errors.add('IBAN length must be between 15 and 34 characters (got ${compact.length}).');
  }
  final country = compact.length >= 2 ? compact.substring(0, 2) : '';
  final expected = _netIbanLengths[country];
  if (expected != null && compact.length != expected) {
    errors.add('Country $country IBANs are $expected characters long (got ${compact.length}).');
  }
  if (compact.length >= 4 && !RegExp(r'^\d{2}').hasMatch(compact.substring(2, 4))) {
    errors.add('Check digits (characters 3–4) must be numeric.');
  }
  bool checksumOk = false;
  if (errors.isEmpty && compact.length >= 5) {
    final rearranged = compact.substring(4) + compact.substring(0, 4);
    checksumOk = _netMod97(_netIbanNumeric(rearranged));
    if (!checksumOk) errors.add('Mod-97 checksum failed — the IBAN is invalid.');
  }
  final valid = errors.isEmpty && checksumOk;
  final grouped = [
    for (var i = 0; i < compact.length; i += 4)
      compact.substring(i, math.min(i + 4, compact.length)),
  ].join(' ');
  final sb = StringBuffer();
  sb.writeln('IBAN VALIDATION');
  sb.writeln('─' * 56);
  sb.writeln('Input (compact): ${compact.isEmpty ? '(empty)' : compact}');
  sb.writeln('Formatted:       ${grouped.isEmpty ? '(empty)' : grouped}');
  sb.writeln('Country code:    ${country.isEmpty ? '—' : country}');
  const countryNames = <String, String>{
    'DE': 'Germany', 'GB': 'United Kingdom', 'FR': 'France', 'ES': 'Spain',
    'IT': 'Italy', 'NL': 'Netherlands', 'CH': 'Switzerland', 'AT': 'Austria',
    'BE': 'Belgium', 'PL': 'Poland', 'SE': 'Sweden', 'NO': 'Norway',
    'DK': 'Denmark', 'FI': 'Finland', 'IE': 'Ireland', 'PT': 'Portugal',
    'CZ': 'Czechia', 'TR': 'Türkiye', 'AE': 'United Arab Emirates',
    'SA': 'Saudi Arabia', 'ZA': 'South Africa', 'BD': 'Bangladesh',
    'IN': 'India', 'PK': 'Pakistan',
  };
  final countryName = countryNames[country];
  if (countryName != null) {
    sb.writeln('Country:         $countryName');
  }
  if (compact.length >= 12) {
    if (country == 'DE') {
      sb.writeln('Bank code (BLZ): ${compact.substring(4, 12)}');
    } else if (country == 'GB') {
      final sort = compact.substring(4, 10);
      sb.writeln('Sort code:       ${sort.substring(0, 2)}-${sort.substring(2, 4)}-${sort.substring(4, 6)}');
    } else if (country == 'FR' || country == 'IT' || country == 'ES') {
      sb.writeln('Bank code:       ${compact.substring(4, 9)}');
    }
  }
  sb.writeln('Check digits:    ${compact.length >= 4 ? compact.substring(2, 4) : '—'}');
  sb.writeln('Length:          ${compact.length} characters${expected != null ? ' (expected $expected for $country)' : ''}');
  sb.writeln('Mod-97 checksum: ${checksumOk ? 'PASS (remainder 1)' : errors.isEmpty ? '—' : 'FAIL'}');
  sb.writeln('Result:          ${valid ? 'VALID IBAN' : 'INVALID IBAN'}');
  if (errors.isNotEmpty) {
    sb.writeln('');
    sb.writeln('Problems:');
    for (final e in errors) {
      sb.writeln('  • $e');
    }
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: valid
        ? 'IBAN $compact is valid (country $country, ${compact.length} characters).'
        : 'IBAN is invalid: ${errors.join(' ')}',
    error: valid ? null : 'Invalid IBAN.',
    meta: {
      'valid': valid,
      'country': country,
      'compact': compact,
      'formatted': grouped,
      'errors': errors,
    },
  );
}

// ── Phone formatter ──────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsIbanValidator() => [
        _txt('input', 'IBAN', def: 'DE89370400440532013000'),
      ];
