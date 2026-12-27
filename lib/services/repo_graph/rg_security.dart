part of '../cubic_repo_graph_service.dart';

/// Security scan rules: exposed API keys/tokens, hardcoded credentials,
/// database URLs, private keys and sensitive files. Reimplemented natively
/// with placeholder filtering and masked reporting.
class RgSecurity {
  RgSecurity._();

  static final RegExp _placeholderRe = RegExp(
    r'(your[_-]?|example|placeholder|change[_-]?me|paste[_-]?here|replace'
    r'|sample|dummy|fake|mock|test[_-]?key|todo|xxxx|\*{4,}|'
    r'<[^>]*>|\[[^\]]*\]|\{[^}]*\}|\.\.\.)',
    caseSensitive: false,
  );

  static final List<RegExp> _skipPathRe = [
    RegExp(r'(^|/)node_modules/'),
    RegExp(r'(^|/)vendor/'),
    RegExp(r'(^|/)\.git/'),
  ];

  static const Map<String, (String, RgSeverity)> _rules = {
    'OpenAI API Key': (
      r'sk-[a-zA-Z0-9]{32,}',
      RgSeverity.critical,
    ),
    'OpenRouter API Key': (
      r'sk-or-[a-zA-Z0-9\-]{20,}',
      RgSeverity.critical,
    ),
    'Anthropic API Key': (
      r'sk-ant-[a-zA-Z0-9\-]{40,}',
      RgSeverity.critical,
    ),
    'Google API Key': (
      r'AIza[0-9A-Za-z\-_]{35}',
      RgSeverity.critical,
    ),
    'Google OAuth Client ID': (
      r'[0-9]{8,}-[0-9A-Za-z_]{32}\.apps\.googleusercontent\.com',
      RgSeverity.info,
    ),
    'GitHub Personal Access Token': (
      r'gh[pousr]_[A-Za-z0-9_]{36,}',
      RgSeverity.high,
    ),
    'Stripe Secret Key': (
      r'sk_live_[0-9a-zA-Z]{24,}',
      RgSeverity.critical,
    ),
    'Stripe Publishable Key': (
      r'pk_live_[0-9a-zA-Z]{24,}',
      RgSeverity.warning,
    ),
    'AWS Access Key ID': (
      r'AKIA[0-9A-Z]{16}',
      RgSeverity.critical,
    ),
    'Twilio API Key': (
      r'SK[0-9a-fA-F]{32}',
      RgSeverity.critical,
    ),
    'SendGrid API Key': (
      r'SG\.[a-zA-Z0-9\-_]{22}\.[a-zA-Z0-9\-_]{43}',
      RgSeverity.critical,
    ),
    'Mailgun API Key': (
      r'key-[0-9a-zA-Z]{32}',
      RgSeverity.critical,
    ),
    'Hugging Face Token': (
      r'hf_[a-zA-Z0-9]{34}',
      RgSeverity.critical,
    ),
    'Replicate API Token': (
      r'r8_[a-zA-Z0-9]{36}',
      RgSeverity.critical,
    ),
    'Mapbox Token': (
      r'pk\.eyJ1[a-zA-Z0-9\-_\.]{20,}',
      RgSeverity.warning,
    ),
    'Slack Bot Token': (
      r'xox[baprs]-[0-9A-Za-z\-]{10,}',
      RgSeverity.high,
    ),
    'Slack Webhook URL': (
      r'''https://hooks\.slack\.com/services/[^\s"'<>]+''',
      RgSeverity.warning,
    ),
    'Discord Bot Token': (
      r'[MN][A-Za-z0-9]{23}\.[A-Za-z0-9\-_]{6}\.[A-Za-z0-9\-_]{27}',
      RgSeverity.high,
    ),
    'Discord Webhook URL': (
      r'''https://discord(?:app)?\.com/api/webhooks/[^\s"'<>]+''',
      RgSeverity.warning,
    ),
    'Supabase Service Role Key': (
      r'sb_secret_[A-Za-z0-9_\-]{20,}',
      RgSeverity.critical,
    ),
    'JWT Token': (
      r'eyJ[A-Za-z0-9\-_]{10,}\.[A-Za-z0-9\-_]{10,}\.[A-Za-z0-9\-_]{10,}',
      RgSeverity.warning,
    ),
    'Generic Bearer Token': (
      r'Bearer\s+[a-zA-Z0-9._\-]{20,}',
      RgSeverity.high,
    ),
    'Database URL': (
      r'''(?:postgres(?:ql)?|mongo(?:db)?|mysql|redis)://[^\s"'<>]+''',
      RgSeverity.critical,
    ),
    'Hardcoded Password': (
      r'''(?:password|passwd|pwd)\s*[:=]\s*["'][^"']{6,}["']''',
      RgSeverity.high,
    ),
    'Hardcoded Secret': (
      r'''(?:secret|api[_-]?key|apikey|auth[_-]?token|access[_-]?token|private[_-]?key|client[_-]?secret)\s*[:=]\s*["'][^"']{8,}["']''',
      RgSeverity.high,
    ),
    'RSA Private Key': (
      r'-----BEGIN RSA PRIVATE KEY-----',
      RgSeverity.critical,
    ),
    'Private Key': (
      r'-----BEGIN PRIVATE KEY-----',
      RgSeverity.critical,
    ),
    'OpenSSH Private Key': (
      r'-----BEGIN OPENSSH PRIVATE KEY-----',
      RgSeverity.critical,
    ),
    'PEM Certificate': (
      r'-----BEGIN CERTIFICATE-----',
      RgSeverity.info,
    ),
  };

  static final Map<String, RegExp> _compiled = {
    for (final e in _rules.entries)
      e.key: RegExp(e.value.$1, caseSensitive: false),
  };

  static const Set<String> _sensitiveKeyFiles = {
    'id_rsa', 'id_dsa', 'id_ecdsa', 'id_ed25519',
  };
  static const Set<String> _sensitiveConfigNames = {
    'credentials.json', 'serviceaccountkey.json', 'secrets.yaml',
    'secrets.yml', 'secrets.json', 'service-account.json',
  };
  static const Set<String> _sensitiveExts = {'.pem', '.key', '.p12', '.pfx'};

  static bool _looksPlaceholder(String value) {
    if (_placeholderRe.hasMatch(value)) return true;
    // All the same character (e.g. "xxxxxxxx", "00000000").
    final stripped = value.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    if (stripped.isNotEmpty && stripped.split('').toSet().length == 1) return true;
    return false;
  }

  static bool isTestLikePath(String path) {
    final p = path.toLowerCase();
    return p.contains('/test/') ||
        p.contains('/tests/') ||
        p.contains('__tests__/') ||
        RegExp(r'\.(test|spec)\.').hasMatch(p) ||
        RegExp(r'_test\.(dart|go|py|js|ts)$').hasMatch(p) ||
        p.contains('mock');
  }

  /// Mask a secret value so reports/logs never echo full credentials.
  static String maskSecret(String secret) {
    final s = secret.trim();
    if (s.isEmpty) return '';
    if (s.length <= 8) return '*' * s.length;
    return '${s.substring(0, 4)}${'*' * math.min(12, s.length - 8)}${s.substring(s.length - 4)}';
  }

  /// Scan all files; returns issues ordered by severity then file/line.
  static List<RgSecurityIssue> scan(List<RgFileNode> files) {
    final issues = <RgSecurityIssue>[];
    for (final file in files) {
      if (file.isBinary) continue;
      final path = file.path;
      if (_skipPathRe.any((re) => re.hasMatch(path))) continue;

      // Whole-file sensitive findings (no content needed for some).
      final lowerName = file.name.toLowerCase();
      final ext = file.extension.toLowerCase();
      if (lowerName.startsWith('.env')) {
        final hasRealValue = _envHasRealValue(file.content);
        if (hasRealValue) {
          issues.add(RgSecurityIssue(
            file: path,
            line: 0,
            secretType: '.env file with values committed',
            severity: RgSeverity.high,
            contentLine: 'Environment file contains assignments',
          ));
        }
        continue; // key/value pairs inside .env are covered by the file-level finding
      }
      if (_sensitiveKeyFiles.contains(lowerName)) {
        issues.add(RgSecurityIssue(
          file: path,
          line: 0,
          secretType: 'Private key file',
          severity: RgSeverity.critical,
          contentLine: 'SSH/private key material stored in the repository',
        ));
        continue;
      }
      if (_sensitiveConfigNames.contains(lowerName)) {
        issues.add(RgSecurityIssue(
          file: path,
          line: 0,
          secretType: 'Sensitive credentials file',
          severity: RgSeverity.critical,
          contentLine: 'Credentials/secrets file stored in the repository',
        ));
      } else if (_sensitiveExts.contains(ext)) {
        issues.add(RgSecurityIssue(
          file: path,
          line: 0,
          secretType: 'Certificate/key file',
          severity: RgSeverity.warning,
          contentLine: 'Binary certificate or key material (.${ext.substring(1)})',
        ));
      }

      if (file.content.isEmpty) continue;
      final testLike = isTestLikePath(path);
      final lines = file.content.split('\n');
      for (var i = 0; i < lines.length; i++) {
        final lineText = lines[i];
        if (lineText.length > 4000) continue;
        for (final rule in _rules.entries) {
          final re = _compiled[rule.key]!;
          for (final m in re.allMatches(lineText)) {
            final raw = m.group(0)!;
            if (_looksPlaceholder(raw)) continue;
            // Skip generic credential matches in obvious test/mock files.
            if (testLike &&
                (rule.key == 'Hardcoded Password' ||
                    rule.key == 'Hardcoded Secret' ||
                    rule.key == 'Generic Bearer Token')) {
              continue;
            }
            issues.add(RgSecurityIssue(
              file: path,
              line: i + 1,
              secretType: rule.key,
              severity: rule.value.$2,
              match: raw,
              contentLine: lineText.trim(),
            ));
          }
        }
      }
    }
    issues.sort((a, b) {
      final s = _severityRank(a.severity).compareTo(_severityRank(b.severity));
      if (s != 0) return s;
      final f = a.file.compareTo(b.file);
      if (f != 0) return f;
      return a.line.compareTo(b.line);
    });
    return issues;
  }

  static int _severityRank(RgSeverity s) => switch (s) {
        RgSeverity.critical => 0,
        RgSeverity.high => 1,
        RgSeverity.warning => 2,
        RgSeverity.info => 3,
      };

  static bool _envHasRealValue(String content) {
    for (final raw in content.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('#') || !line.contains('=')) continue;
      final value = line.substring(line.indexOf('=') + 1).trim();
      if (value.isEmpty) continue;
      if (_looksPlaceholder(value)) continue;
      return true;
    }
    return false;
  }

  /// Group issues by file, preserving severity order.
  static Map<String, List<RgSecurityIssue>> groupByFile(
      List<RgSecurityIssue> issues) {
    final out = <String, List<RgSecurityIssue>>{};
    for (final issue in issues) {
      (out[issue.file] ??= []).add(issue);
    }
    return out;
  }

  /// Pre-written AI fix prompt for one issue (masked secret only).
  static String aiFixPrompt(RgSecurityIssue issue) {
    final masked = maskSecret(issue.match);
    final where = issue.line > 0
        ? '${issue.file} line ${issue.line}'
        : '${issue.file} (whole file)';
    return 'You are a security engineer. A secret scan of this repository '
        'found a "${issue.secretType}" issue at $where.\n\n'
        '${issue.line > 0 ? 'Matched value (masked): $masked\n\n' : ''}'
        '1. Replace the hardcoded secret with an environment variable or a '
        'secure secret store; keep secret-bearing env/config files out of version control.\n'
        '2. Keep the existing API and behaviour unchanged.\n'
        '3. Show the minimal diff for the affected file and explain how to '
        'rotate/revoke the exposed credential.';
  }

  /// Step-by-step manual remediation guide for one issue.
  static String manualFixGuide(RgSecurityIssue issue) {
    final steps = <String>[];
    final type = issue.secretType;
    if (type.contains('.env')) {
      steps.addAll([
        'Remove the .env file from version control: git rm --cached .env',
        'Add .env (and .env.*) to .gitignore.',
        'Rotate every credential that was inside the committed file.',
        'Commit a .env.example with placeholder keys only.',
      ]);
    } else if (type.contains('Private Key') ||
        type.contains('Certificate') ||
        type.contains('credentials file')) {
      steps.addAll([
        'Remove the key/certificate file from the repository and history (git filter-repo / BFG).',
        'Revoke or rotate the key at the provider immediately.',
        'Store new keys outside the repo (secret manager, CI secrets, env vars).',
      ]);
    } else if (type.contains('Database')) {
      steps.addAll([
        'Move the connection string into a DATABASE_URL environment variable.',
        'Change the database password and restrict network access to the DB.',
        'Never commit real credentials; use a local .env that stays untracked.',
      ]);
    } else if (type.contains('Password') || type.contains('Secret')) {
      steps.addAll([
        'Move the hardcoded value to an environment variable or secure storage.',
        'Rotate the credential if it was ever committed.',
        'Reference it through config/env instead of a literal string.',
      ]);
    } else {
      steps.addAll([
        'Revoke/rotate the exposed key immediately (it must be treated as compromised).',
        'Replace the literal with an environment variable loaded at runtime.',
        'Store it in a secret manager or CI/CD secrets; keep secret-bearing env/config files out of version control.',
      ]);
    }
    steps.add('Re-run the security scan to confirm the issue is gone.');
    final buf = StringBuffer()
      ..writeln('Manual fix guide — ${issue.secretType}')
      ..writeln(issue.line > 0
          ? 'Location: ${issue.file}:${issue.line}'
          : 'Location: ${issue.file}')
      ..writeln();
    for (var i = 0; i < steps.length; i++) {
      buf.writeln('${i + 1}. ${steps[i]}');
    }
    return buf.toString().trimRight();
  }
}
