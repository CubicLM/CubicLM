/// CubicFiles — PIN-protected Safe Vault screen.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/file_manager/fs_entry.dart';
import '../../services/file_manager/vault_service.dart';
import '../../utils/app_snackbar.dart';

class VaultView extends StatefulWidget {
  final VaultService? service;
  const VaultView({super.key, this.service});

  @override
  State<VaultView> createState() => _VaultViewState();
}

class _VaultViewState extends State<VaultView> {
  late final VaultService _vaultService = widget.service ?? VaultService();
  final _pinCtrl = TextEditingController();
  bool _unlocked = false;
  String? _enteredPin;
  List<FsEntry> _vaultFiles = [];
  bool _loading = false;

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _unlockVault() async {
    if (_pinCtrl.text.length < 4) {
      AppSnackbar.showTop('PIN Required', 'Enter at least a 4-character PIN',
          logHistory: false);
      return;
    }
    setState(() {
      _enteredPin = _pinCtrl.text;
      _unlocked = true;
    });
    _pinCtrl.clear();
    await _loadVaultFiles();
  }

  Future<void> _loadVaultFiles() async {
    setState(() => _loading = true);
    final files = await _vaultService.listVaultEntries();
    if (mounted) {
      setState(() {
        _vaultFiles = files;
        _loading = false;
      });
    }
  }

  Future<void> _restore(FsEntry entry) async {
    const destination = '/storage/emulated/0/Download';
    try {
      final result = await _vaultService.decryptFromVault(
          entry.path, destination, _enteredPin!);
      if (result != null && mounted) {
        AppSnackbar.showTop('Restored File', 'Saved to Downloads: $result',
            logHistory: false);
        await _loadVaultFiles();
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showTop('Could not restore', e.toString(), logHistory: false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('Safe Vault',
            style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700, fontSize: 16)),
        actions: [
          if (_unlocked)
            IconButton(
              tooltip: 'Lock vault',
              icon: const Icon(LucideIcons.lock),
              onPressed: () => setState(() {
                _unlocked = false;
                _enteredPin = null;
                _vaultFiles = [];
              }),
            ),
        ],
      ),
      body: !_unlocked ? _buildPinScreen(theme) : _buildVaultContent(theme),
    );
  }

  Widget _buildPinScreen(ThemeData theme) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                color: theme.primaryColor.withValues(alpha: 0.12),
                shape: BoxShape.circle),
            child: Icon(LucideIcons.lock, size: 56, color: theme.primaryColor),
          ),
          const SizedBox(height: 20),
          Text('Encrypted Safe Vault',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(
            'Enter the PIN used when encrypting your private files. Keep it safe: a forgotten PIN cannot be recovered.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 13, color: theme.hintColor),
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: 240,
            child: TextField(
              controller: _pinCtrl,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 16,
              textAlign: TextAlign.center,
              style: GoogleFonts.firaCode(fontSize: 20, letterSpacing: 8),
              decoration: InputDecoration(
                hintText: '••••',
                counterText: '',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onSubmitted: (_) => _unlockVault(),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _unlockVault,
            icon: const Icon(LucideIcons.key, size: 18),
            label: const Text('Unlock Vault'),
            style: ElevatedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14))),
          ),
        ]),
      ),
    );
  }

  Widget _buildVaultContent(ThemeData theme) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_vaultFiles.isEmpty) {
      return Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(LucideIcons.shieldCheck, size: 64, color: theme.hintColor),
          const SizedBox(height: 16),
          Text('Safe Vault is Empty',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text('Choose "Encrypt to Vault" in a file menu to add a file.',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12, color: theme.hintColor)),
        ]),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _vaultFiles.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final entry = _vaultFiles[index];
        return Card(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: ListTile(
            leading: Icon(LucideIcons.fileLock2, color: theme.primaryColor),
            title: Text(entry.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w600, fontSize: 14)),
            subtitle: Text(formatBytes(entry.sizeBytes),
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12, color: theme.hintColor)),
            trailing: IconButton(
              icon: const Icon(LucideIcons.unlock, size: 18),
              tooltip: 'Restore to Downloads',
              onPressed: () => _restore(entry),
            ),
          ),
        );
      },
    );
  }
}
