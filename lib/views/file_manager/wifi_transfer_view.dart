/// CubicFiles — Wi-Fi File Transfer & PC Web Server View.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../services/file_manager/wifi_transfer_service.dart';

class WifiTransferView extends StatefulWidget {
  final WifiTransferService? service;
  const WifiTransferView({super.key, this.service});

  @override
  State<WifiTransferView> createState() => _WifiTransferViewState();
}

class _WifiTransferViewState extends State<WifiTransferView> {
  late final WifiTransferService _service =
      widget.service ?? WifiTransferService();
  String _ipAddress = '127.0.0.1';
  bool _starting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadIp();
  }

  Future<void> _loadIp() async {
    final ip = await _service.getLocalIp();
    if (mounted) setState(() => _ipAddress = ip);
  }

  Future<void> _toggleServer() async {
    setState(() {
      _starting = true;
      _error = null;
    });
    if (_service.isRunning) {
      await _service.stopServer();
    } else {
      final started = await _service.startServer(port: 8080);
      if (!started) _error = 'Could not start the server. Try again on Wi-Fi.';
      if (started) await _loadIp();
    }
    if (mounted) setState(() => _starting = false);
  }

  @override
  void dispose() {
    // This screen owns its private service. An injected service is shared and
    // remains running so navigation does not interrupt transfers.
    if (widget.service == null) _service.stopServer();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isRunning = _service.isRunning;
    final serverUrl = 'http://$_ipAddress:${_service.port}';
    return Scaffold(
      appBar: AppBar(
        title: Text('Wi-Fi Web Transfer',
            style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700, fontSize: 16)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: (isRunning ? Colors.green : theme.primaryColor)
                    .withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(isRunning ? LucideIcons.wifi : LucideIcons.wifiOff,
                  size: 64,
                  color: isRunning ? Colors.green : theme.primaryColor),
            ),
            const SizedBox(height: 24),
            Text(isRunning ? 'Server Active' : 'Wi-Fi Server Offline',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(
              'Connect your PC or tablet to the same Wi-Fi network. Open the address below in a browser to browse and download shared files.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13, color: theme.hintColor),
            ),
            const SizedBox(height: 20),
            if (isRunning) ...[
              QrImageView(
                data: serverUrl,
                size: 180,
                backgroundColor: Colors.white,
              ),
              const SizedBox(height: 16),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border:
                      Border.all(color: Colors.green.withValues(alpha: 0.4)),
                ),
                child: SelectableText(serverUrl,
                    style: GoogleFonts.firaCode(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.green.shade600)),
              ),
              const SizedBox(height: 16),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            ElevatedButton.icon(
              onPressed: _starting ? null : _toggleServer,
              icon: Icon(isRunning ? LucideIcons.power : LucideIcons.play,
                  size: 20),
              label: Text(isRunning ? 'Stop Server' : 'Start Wireless Server'),
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    isRunning ? Colors.red.shade600 : theme.primaryColor,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
