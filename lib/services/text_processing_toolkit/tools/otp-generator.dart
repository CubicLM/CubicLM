part of '../../text_processing_toolkit_service.dart';

/// OTP Generator — tool implementation (otp-generator).

TptResult _secOtp(Map<String, dynamic> v) {
  final secretRaw = _s(v, 'secret', 'JBSWY3DPEHPK3PXP');
  final period = _i(v, 'period', 30).clamp(1, 3600);
  final digits = _i(v, 'digits', 6).clamp(6, 8);
  final algo = _s(v, 'algo', 'SHA1');
  final label = _s(v, 'label', 'CubicLM:user@example.com');
  final cleaned = secretRaw.replaceAll(RegExp(r'[\s\-]'), '').toUpperCase();
  final secretBytes = _base32Decode(cleaned);
  if (secretBytes.isEmpty) throw ArgumentError('Enter a valid Base32 secret.');
  final counter = (DateTime.now().millisecondsSinceEpoch ~/ 1000) ~/ period;
  final counterBytes = Uint8List(8);
  var tmp = counter;
  for (var i = 7; i >= 0; i--) {
    counterBytes[i] = tmp & 0xFF;
    tmp >>= 8;
  }
  final hmacAlgo = algo == 'SHA512'
      ? 'SHA512'
      : algo == 'SHA256'
          ? 'SHA256'
          : 'SHA1';
  final mac = _secHmacBytes(hmacAlgo, secretBytes, counterBytes);
  final offset = mac.last & 0x0F;
  final binary = ((mac[offset] & 0x7F) << 24) |
      ((mac[offset + 1] & 0xFF) << 16) |
      ((mac[offset + 2] & 0xFF) << 8) |
      (mac[offset + 3] & 0xFF);
  final mod = math.pow(10, digits).toInt();
  final code = (binary % mod).toString().padLeft(digits, '0');
  final secondsRemaining = period - (DateTime.now().millisecondsSinceEpoch ~/ 1000) % period;
  final otpAuth = 'otpauth://totp/${Uri.encodeComponent(label)}?secret=${Uri.encodeComponent(cleaned)}&digits=$digits&period=$period&algorithm=$algo';
  final sb = StringBuffer();
  sb.writeln('ONE-TIME CODE');
  sb.writeln('─' * 56);
  sb.writeln('Code:             $code');
  sb.writeln('Algorithm:        HMAC-$algo, $digits digits');
  sb.writeln('Counter:          $counter (period ${period}s)');
  sb.writeln('Valid for:        ~$secondsRemaining more seconds');
  sb.writeln('');
  sb.writeln('otpauth URL:');
  sb.writeln(otpAuth);
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'TOTP code $code (valid ~${secondsRemaining}s).',
    meta: {'code': code, 'counter': counter, 'secondsRemaining': secondsRemaining},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsOtpGenerator() => [
        _txt('secret', 'Base32 secret', def: 'JBSWY3DPEHPK3PXP'),
        _num('period', 'Period (seconds)', def: 30, min: 1),
        _num('digits', 'Digits', def: 6, min: 6, max: 8),
        _choice('algo', 'Algorithm', 'SHA1|SHA256|SHA512', def: 'SHA1'),
        _txt('label', 'Account label', def: 'CubicLM:user@example.com'),
      ];
