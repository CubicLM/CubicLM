part of '../../text_processing_toolkit_service.dart';

/// Phone Formatter — tool implementation (phone-formatter).

class _NetCountry {
  final String code;
  final String name;
  final int nsnMin;
  final int nsnMax;
  final List<int> groups;
  const _NetCountry(this.code, this.name, this.nsnMin, this.nsnMax, this.groups);
}

const Map<String, _NetCountry> _netCountries = {
  'US': _NetCountry('1', 'United States / Canada (NANP)', 10, 10, [3, 3, 4]),
  'CA': _NetCountry('1', 'Canada (NANP)', 10, 10, [3, 3, 4]),
  'GB': _NetCountry('44', 'United Kingdom', 10, 10, [2, 4, 4]),
  'BD': _NetCountry('880', 'Bangladesh', 10, 11, [4, 6]),
  'IN': _NetCountry('91', 'India', 10, 10, [5, 5]),
  'DE': _NetCountry('49', 'Germany', 10, 11, [3, 4, 4]),
  'FR': _NetCountry('33', 'France', 9, 9, [1, 2, 2, 2, 2]),
  'JP': _NetCountry('81', 'Japan', 10, 11, [2, 4, 4]),
  'AU': _NetCountry('61', 'Australia', 9, 9, [1, 3, 3, 3]),
};

_NetCountry? _netDetectCountry(String digits) {
  final sorted = _netCountries.values.toList()
    ..sort((a, b) => b.code.length.compareTo(a.code.length));
  for (final c in sorted) {
    if (digits.startsWith(c.code)) {
      final nsn = digits.substring(c.code.length);
      if (nsn.length >= c.nsnMin - 1 && nsn.length <= c.nsnMax + 1) return c;
    }
  }
  return null;
}

String _netGroupNational(String nsn, List<int> groups) {
  final parts = <String>[];
  var idx = 0;
  for (final g in groups) {
    if (idx >= nsn.length) break;
    final end = math.min(idx + g, nsn.length);
    parts.add(nsn.substring(idx, end));
    idx = end;
  }
  if (idx < nsn.length) {
    if (parts.isNotEmpty) {
      parts[parts.length - 1] = '${parts.last}${nsn.substring(idx)}';
    } else {
      parts.add(nsn.substring(idx));
    }
  }
  return parts.join(' ');
}

TptResult _netPhoneFormatter(Map<String, dynamic> v) {
  final input = _s(v, 'input', '+14155552671').trim();
  final region = _s(v, 'region', 'US').toUpperCase().clampRegion();
  if (input.isEmpty) throw ArgumentError('Enter a phone number.');
  var digits = input.replaceAll(RegExp(r'[^0-9+]'), '');
  var international = digits.startsWith('+') || digits.startsWith('00');
  digits = digits.replaceAll('+', '');
  if (digits.startsWith('00')) digits = digits.substring(2);

  _NetCountry? country;
  String nsn = digits;
  if (international) {
    country = _netDetectCountry(digits);
    if (country != null) nsn = digits.substring(country.code.length);
  } else {
    country = _netCountries[region];
    if (country != null) {
      if (nsn.startsWith('0')) nsn = nsn.substring(1);
      if (nsn.startsWith(country.code) && nsn.length > country.nsnMax) {
        nsn = nsn.substring(country.code.length);
      }
    }
  }

  final errors = <String>[];
  if (country == null) {
    if (digits.length < 7 || digits.length > 15) {
      errors.add('International numbers must be 7–15 digits (got ${digits.length}).');
    }
  } else {
    if (nsn.length < country.nsnMin || nsn.length > country.nsnMax) {
      errors.add('${country.name} national numbers are ${country.nsnMin}–${country.nsnMax} digits (got ${nsn.length}: "$nsn").');
    }
  }
  final e164 = country != null ? '+${country.code}$nsn' : '+$digits';
  final intlDisplay = country != null
      ? '+${country.code} ${_netGroupNational(nsn, country.groups)}'
      : e164;
  final nationalDisplay = country != null
      ? _netGroupNational('0$nsn', country.groups)
      : digits;
  final valid = errors.isEmpty;
  final sb = StringBuffer();
  sb.writeln('PHONE NUMBER');
  sb.writeln('─' * 56);
  sb.writeln('Input:            $input');
  if (country != null) {
    sb.writeln('Country:          ${country.name} (+${country.code})');
    sb.writeln('National number:  $nsn');
  } else {
    sb.writeln('Country:          Unknown — showing generic E.164 grouping');
  }
  sb.writeln('E.164:            $e164');
  sb.writeln('International:    $intlDisplay');
  sb.writeln('National:         $nationalDisplay');
  sb.writeln('Validity:         ${valid ? 'Plausible length for the detected country' : 'QUESTIONABLE'}');
  if (errors.isNotEmpty) {
    sb.writeln('');
    for (final e in errors) {
      sb.writeln('  • $e');
    }
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: valid ? 'Formatted as $e164 ($intlDisplay).' : 'Number looks invalid: ${errors.join(' ')}',
    meta: {
      'e164': e164,
      'international': intlDisplay,
      'national': nationalDisplay,
      'country': country?.name,
      'valid': valid,
      'errors': errors,
    },
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsPhoneFormatter() => [
        _txt('input', 'Phone number', def: '+14155552671'),
        _choice('region', 'Default region', 'US|GB|BD|IN|DE|FR|JP|AU|CA', def: 'US'),
      ];
