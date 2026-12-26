part of '../../text_processing_toolkit_service.dart';

/// WiFi QR Code — tool implementation (wifi-qr-gen).

TptResult _mediaWifiQr(Map<String, dynamic> v) {
  final encryption = _s(v, 'encryption', 'WPA');
  final ssid = _s(v, 'ssid', 'MyWiFi');
  final password = _s(v, 'password', 'secret123');
  final hidden = _b(v, 'hidden');
  final size = _i(v, 'size', 512).clamp(64, 2048);
  if (ssid.isEmpty) throw ArgumentError('Enter the network name (SSID).');
  final type = encryption == 'nopass' ? 'nopass' : encryption;
  final payload = StringBuffer('WIFI:T:$type;S:${_mediaWifiEscape(ssid)};');
  if (type != 'nopass') payload.write('P:${_mediaWifiEscape(password)};');
  if (hidden) payload.write('H:true;');
  payload.write(';');
  final image = _mediaRenderQr(
      payload.toString(), QrErrorCorrectLevel.M, const _Rgb(0, 0, 0), const _Rgb(255, 255, 255), size);
  return _mediaImageResult(
    'Wi-Fi QR code\nSSID: $ssid\nSecurity: $encryption${hidden ? '\nHidden: true' : ''}\nPayload: ${payload.toString()}',
    'Wi-Fi QR code for "$ssid" generated.',
    image,
    'png',
    name: 'wifi-qr.png',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsWifiQrGen() => [
        _choice('encryption', 'Encryption', 'WPA|WEP|nopass'),
        _txt('ssid', 'Network name (SSID)', def: 'MyWiFi'),
        _txt('password', 'Password', def: 'secret123'),
        _bool('hidden', 'Hidden network'),
        _num('size', 'Size (px)', def: 512, min: 64, max: 2048),
      ];
