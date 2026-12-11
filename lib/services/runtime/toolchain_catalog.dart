/// CubicLM Runtime Toolchains — bundle catalog (pure Dart).
///
/// Mirrors the reference app's toolchain setup (core Ubuntu runtime +
/// opt-in Python / Android / C++ / PHP stacks) as data: what to download,
/// how big it is, and which marker file proves it is installed.
///
/// Bundles are `.tar.gz` archives published under a base URL (overrideable
/// in Settings for self-hosting). Sizes are discovered at download time via
/// `Content-Length` — the catalog carries file names + versions, never
/// faked byte counts. SHA-256 is verified from the embedded value when
/// present, otherwise from a `<file>.sha256` sidecar next to the bundle.
library;

/// Toolchain stack ids. `core` (Ubuntu rootfs + node/npm/git) is required
/// by every other stack.
enum ToolchainId {
  core,
  node,
  python,
  android,
  cpp,
  php,
  go,
  rust,
  bun,
  ruby,
  sqlite,
  ffmpeg,
}

/// Per-stack install state.
enum ToolchainState {
  unknown,
  notInstalled,
  downloading,
  queued,
  verifying,
  extracting,
  ready,
  failed,
}

/// One downloadable archive.
class RuntimeBundle {
  final String fileName;
  final String version;
  final String sha256;
  final String title;

  const RuntimeBundle({
    required this.fileName,
    required this.version,
    this.sha256 = '',
    required this.title,
  });

  bool get hasEmbeddedChecksum =>
      sha256.trim().length >= 64;
}

/// Long-form documentation for one stack (detail page): what it is
/// used for, its history/creators, official website, license and
/// bundled brand icon. Proper credit for upstream owners.
class ToolchainDetail {
  final String description;
  final String history;
  final String websiteUrl;
  final String creator;
  final String license;
  final String? iconAsset;

  const ToolchainDetail({
    required this.description,
    required this.history,
    required this.websiteUrl,
    required this.creator,
    required this.license,
    this.iconAsset,
  });
}

/// One installable toolchain stack (MH "toolchain" picker row).
class ToolchainStack {
  final ToolchainId id;
  final String title;
  final String subtitle;
  final List<RuntimeBundle> bundles;
  final bool needsCore;
  final String downloadNote;

  /// False while no bundle is published: the UI shows "Coming soon"
  /// instead of a doomed Install button (failed taps used to spam the
  /// Runtime log lane).
  final bool available;

  const ToolchainStack({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.bundles,
    this.needsCore = true,
    required this.downloadNote,
    this.available = true,
  });
}

/// Catalog + pure path helpers (unit-tested).
class ToolchainCatalog {
  /// Default bundle host. Override in Settings → Runtime for self-hosting.
  static const defaultBaseUrl =
      'https://github.com/CubicLM/CubicLM/releases/download/runtime-2026.09';

  /// All installable stacks in setup-wizard order.
  static List<ToolchainStack> stacks() => const [
        ToolchainStack(
          id: ToolchainId.core,
          title: 'Core Ubuntu runtime',
          subtitle: 'Ubuntu 20.04 ARM64 userspace + shell tooling',
          bundles: [
            RuntimeBundle(
              fileName: 'cubiclm-core-arm64.tar.gz',
              sha256:
                  'cc850e833386a4116c1e966bc1197cdbc3208a7892fb969ff77fa0448138ebea',
              version: 'ubuntu-20.04.5-arm64',
              title: 'Core rootfs',
            ),
          ],
          needsCore: false,
          downloadNote: 'One-time download, then everything runs on-device.',
        ),
        ToolchainStack(
          id: ToolchainId.node,
          title: 'Node.js LTS',
          subtitle: 'node, npm, npx for web builds + dev servers',
          bundles: [
            RuntimeBundle(
              fileName: 'cubiclm-node-arm64.tar.gz',
              sha256:
                  'edd2afb0ab122bb3a6838f7cff67c8af63b3832ca5c28348ee09c0a030682f9e',
              version: 'node-24.21.0-arm64',
              title: 'Node.js overlay',
            ),
          ],
          downloadNote: 'Required for CubicWeb builds and preview servers.',
        ),
        ToolchainStack(
          id: ToolchainId.python,
          title: 'Python suite',
          subtitle: 'Python 3.12, pip, venv',
          bundles: [
            RuntimeBundle(
              fileName: 'cubiclm-python-arm64.tar.gz',
              sha256:
                  'a66c98ab150d78aac1365575ee4dc334dfe98fdd6011c1e23e4973f9f37d19db',
              version: 'python-3.12.16-arm64',
              title: 'Python overlay',
            ),
          ],
          downloadNote:
              'Python 3.12 (~47 MB download) — modern Flask/Django/FastAPI ready.',
        ),
        ToolchainStack(
          id: ToolchainId.android,
          title: 'Android & JVM',
          subtitle: 'OpenJDK 17 + Gradle 8.7 + ARM64 aapt2 — on-device APK builds',
          bundles: [
            RuntimeBundle(
              fileName: 'cubiclm-android-arm64.tar.gz',
              sha256:
                  'f4a8968f957e332afd2bed8f8c651b9c6d065ba9b57fd7df9dbce59a2149fed7',
              version: 'jdk-17.0.21.1-gradle-8.7-bt-34.0.3-arm64',
              title: 'Android & JVM overlay',
            ),
          ],
          downloadNote:
              'Large download (~370 MB). Enables build/test commands and javac/d8/aapt2/apksigner on-device.',
        ),
        ToolchainStack(
          id: ToolchainId.cpp,
          title: 'C / C++ suite',
          subtitle: 'GCC 9, Clang 10, Make, CMake, GDB',
          bundles: [
            RuntimeBundle(
              fileName: 'cubiclm-cpp-arm64.tar.gz',
              sha256:
                  '26685bf3a1d0009a6810a3b69b1958d4f2d1c0451ed483c9352dd0c8a8c9bd0a',
              version: 'gcc-9.3.0-clang-10.0.0-cmake-3.16.3-arm64',
              title: 'Compiler overlay',
            ),
          ],
          downloadNote: 'For native compilation inside the runtime.',
        ),
        ToolchainStack(
          id: ToolchainId.php,
          title: 'PHP runtime',
          subtitle: 'PHP 8.5 CLI + Composer',
          bundles: [
            RuntimeBundle(
              fileName: 'cubiclm-php-arm64.tar.gz',
              sha256:
                  'd2c2facf6e38c962b9f178ac09b5c6bea0828aa49d709507d2d6189b83b2e4b7',
              version: 'php-8.5.8-arm64',
              title: 'PHP overlay',
            ),
          ],
          downloadNote:
              'PHP 8.5 static (~33 MB download) — Laravel-ready.',
        ),
        ToolchainStack(
          id: ToolchainId.go,
          title: 'Go',
          subtitle: 'Go toolchain for CLI tools and backend services',
          bundles: [
            RuntimeBundle(
              fileName: 'cubiclm-go-arm64.tar.gz',
              sha256:
                  'e748be10b2cdfcbf1a27cf51a16bf1e539ae21b40f2b0b6487397da6cd8b5223',
              version: 'go1.27.5-arm64',
              title: 'Go overlay',
            ),
          ],
          downloadNote:
              'Go 1.27.5 (~68 MB download) — go build/run for CLI tools and services.',
        ),
        ToolchainStack(
          id: ToolchainId.rust,
          title: 'Rust',
          subtitle: 'rustc + cargo for fast native binaries',
          bundles: [
            RuntimeBundle(
              fileName: 'cubiclm-rust-arm64.tar.gz',
              sha256:
                  'f3fc2cd5372a3bad608dff23eb7a7a95d4608af31865c3dfcc623476ef080d85',
              version: 'rust-1.100.1-arm64',
              title: 'Rust overlay',
            ),
          ],
          downloadNote:
              'rustc + cargo + std (~180 MB download) — compiles native binaries in the guest.',
        ),
        ToolchainStack(
          id: ToolchainId.bun,
          title: 'Bun',
          subtitle: 'Fast JS/TS runtime + package manager',
          bundles: [
            RuntimeBundle(
              fileName: 'cubiclm-bun-arm64.tar.gz',
              sha256:
                  'cb7988c690517fc78de01226cf1b3b4f04988801da9be16173b4381a34e89b1d',
              version: 'bun-1.4.5-arm64',
              title: 'Bun overlay',
            ),
          ],
          downloadNote:
              'Bun 1.4.5 (~53 MB download) — fast JS/TS execution and installs.',
        ),
        ToolchainStack(
          id: ToolchainId.ruby,
          title: 'Ruby',
          subtitle: 'Ruby 2.7 + RubyGems',
          bundles: [
            RuntimeBundle(
              fileName: 'cubiclm-ruby-arm64.tar.gz',
              sha256:
                  '82e89c72c1b93f51935b80a7ed7c2e16ea0a14f8342d2c52bdaad717a326f71c',
              version: 'ruby-2.7-arm64',
              title: 'Ruby overlay',
            ),
          ],
          downloadNote:
              'Ruby 2.7 (~20 MB download) — scripts, gems and classic Rails apps.',
        ),
        ToolchainStack(
          id: ToolchainId.sqlite,
          title: 'SQLite',
          subtitle: 'SQLite 3 command-line tool + library',
          bundles: [
            RuntimeBundle(
              fileName: 'cubiclm-sqlite-arm64.tar.gz',
              sha256:
                  '19b0defe407249ab2098d30f3325f15a060186804064175cecfe67bf9c0b723f',
              version: 'sqlite-3.31-arm64',
              title: 'SQLite overlay',
            ),
          ],
          downloadNote:
              'SQLite 3 (~10 MB download) — inspect and query local databases.',
        ),
        ToolchainStack(
          id: ToolchainId.ffmpeg,
          title: 'FFmpeg',
          subtitle: 'FFmpeg + ffprobe for media conversion',
          bundles: [
            RuntimeBundle(
              fileName: 'cubiclm-ffmpeg-arm64.tar.gz',
              sha256:
                  '67b1ff08763dc97dfddae64ec6fea47fd46a5ba04689c9473cd9f12d3fcfe0a4',
              version: 'ffmpeg-8.1-arm64',
              title: 'FFmpeg overlay',
            ),
          ],
          downloadNote:
              'FFmpeg 8.1 static (~199 MB download) — audio/video conversion for documents and slides.',
        ),
      ];

  static ToolchainStack stackOf(ToolchainId id) =>
      stacks().firstWhere((s) => s.id == id);

  /// Long-form documentation per stack for the detail page: what
  /// it is used for, its history/creators, official website and
  /// license — proper credit for the upstream projects whose
  /// binaries these bundles redistribute.
  static const toolchainDetails = <ToolchainId, ToolchainDetail>{
    ToolchainId.core: ToolchainDetail(
      description:
          'The isolated Ubuntu 20.04 ARM64 Linux userspace that everything '
          'else runs inside. Terminal commands, dev servers '
          '(Node/Python/PHP/Go/Rust…) and the CubicApp Gradle build all '
          'execute here through PRoot — a user-space container that needs '
          'no root. Includes the base shell tooling (bash, coreutils, '
          'apt/dpkg) plus the PRoot runner and loader.',
      history:
          'Ubuntu was created by Canonical (founded by Mark Shuttleworth) '
          'and first released in October 2004 as Ubuntu 4.10 "Warty '
          'Warthog", becoming one of the world\'s most popular Linux '
          'distributions; the bundled base is the 20.04 LTS line from '
          'April 2020. PRoot (proot-me project, GPLv2) provides the '
          'user-mode container technology; the Android builds bundled '
          'here come from the Termux project.',
      websiteUrl: 'https://ubuntu.com',
      creator: 'Canonical (Ubuntu) · proot-me project (PRoot)',
      license: 'GPL (Ubuntu base) · GPLv2 (PRoot binaries)',
      iconAsset: 'assets/toolchain/obuntu.png',
    ),
    ToolchainId.node: ToolchainDetail(
      description:
          'JavaScript/TypeScript runtime (node, npm, npx) used by '
          'CubicWeb previews and dev servers — Next.js, Vite, Astro, '
          'Nuxt, SvelteKit and plain Node services all run on it.',
      history:
          'Node.js was created by Ryan Dahl and released in 2009, bringing '
          'the V8 JavaScript engine to the server. It is now maintained '
          'by the OpenJS Foundation and a large contributor community; '
          'long-term-support releases like the v24 line bundled here are '
          'supported for years.',
      websiteUrl: 'https://nodejs.org',
      creator: 'OpenJS Foundation (created by Ryan Dahl)',
      license: 'MIT',
      iconAsset: 'assets/toolchain/nodejs.png',
    ),
    ToolchainId.python: ToolchainDetail(
      description:
          'Python 3.12 interpreter with pip and venv — runs Flask, '
          'Django, FastAPI and general scripts in CubicWeb previews '
          'and the terminal.',
      history:
          'Python was created by Guido van Rossum at Centrum Wiskunde & '
          'Informatica in the Netherlands and first released in February '
          '1991. Van Rossum served as "Benevolent Dictator For Life" '
          'until 2018; today the language is stewarded by the Python '
          'Software Foundation and an elected steering council. Python '
          '3.12 (bundled here) arrived in October 2023.',
      websiteUrl: 'https://www.python.org',
      creator: 'Python Software Foundation (created by Guido van Rossum)',
      license: 'PSF License (BSD-style)',
      iconAsset: 'assets/toolchain/python.png',
    ),
    ToolchainId.android: ToolchainDetail(
      description:
          'The full on-device APK build chain: OpenJDK 17, Gradle, the '
          'Android SDK platform/build-tools and static ARM64 '
          'aapt2/zipalign. Powers CubicApp Builder’s one-tap APK builds '
          'and any javac/Gradle work in the terminal.',
      history:
          'Java was created by James Gosling at Sun Microsystems in 1995; '
          'OpenJDK (from which the bundled Temurin builds derive) was '
          'open-sourced by Sun in 2006–07 and is stewarded today by '
          'Oracle and the OpenJDK community under the Eclipse Adoptium '
          'project. Android was founded by Andy Rubin and teammates in '
          '2003 and acquired by Google in 2005. Gradle, created by Hans '
          'Dockter, first released in 2007.',
      websiteUrl: 'https://developer.android.com',
      creator:
          'Eclipse Adoptium / Oracle (JDK) · Google (Android) · Gradle Inc.',
      license: 'GPLv2+CPE (JDK) · Apache-2.0 (Gradle, AOSP tools)',
      iconAsset: 'assets/toolchain/android_jvm.png',
    ),
    ToolchainId.cpp: ToolchainDetail(
      description:
          'Native C/C++ compilation inside the guest: GCC/G++ 9, '
          'Clang 10, Make, CMake and GDB — for building native helper '
          'binaries and Node/Python native addons.',
      history:
          'GCC began in 1985 as part of the GNU Project founded by Richard '
          'Stallman (Free Software Foundation); GCC 1.0 shipped in 1987 '
          'and remains the most widely used open-source C/C++ compiler. '
          'Clang grew out of Apple’s LLVM project (Chris Lattner, 2007) '
          'and is maintained by the LLVM Foundation. Make dates to Bell '
          'Labs (1976) and CMake to Kitware (2000).',
      websiteUrl: 'https://gcc.gnu.org',
      creator: 'GNU Project / FSF (GCC) · LLVM Foundation (Clang)',
      license: 'GPLv3+ (GCC) · Apache-2.0 with LLVM exception (Clang)',
      iconAsset: 'assets/toolchain/C.png',
    ),
    ToolchainId.php: ToolchainDetail(
      description:
          'PHP 8.5 CLI (fully static build) plus Composer — runs '
          'classic PHP sites and modern Laravel-style projects in '
          'CubicWeb previews and the terminal.',
      history:
          'PHP was created by Rasmus Lerdorf in 1994 as "Personal Home '
          'Page" tools. Zeev Suraski and Andi Gutmans rewrote it as '
          'PHP 3 (1998) at Zend Technologies, who then built the Zend '
          'Engine behind PHP 4/5/7/8. PHP 8 (2020) added the JIT '
          'compiler; development is community-led through the php-src '
          'project. The bundled 8.5 series began in late 2025.',
      websiteUrl: 'https://www.php.net',
      creator: 'The PHP Group (created by Rasmus Lerdorf)',
      license: 'PHP License (BSD-style) · Composer MIT',
      iconAsset: 'assets/toolchain/php.png',
    ),
    ToolchainId.go: ToolchainDetail(
      description:
          'Go toolchain (compiler + go command) at usr/local/go — '
          'build and run fast native arm64 CLI tools and backend '
          'services (Gin, Fiber, standard net/http).',
      history:
          'Go was designed at Google by Robert Griesemer, Rob Pike and '
          'Ken Thompson and publicly released in November 2009. It was '
          'created in response to slow C++ build times and the '
          'complexity of large server systems at Google, favouring '
          'simplicity, fast compiles and built-in concurrency. It is '
          'maintained by the Go team with the open-source community.',
      websiteUrl: 'https://go.dev',
      creator: 'Google (Go team)',
      license: 'BSD-3-Clause',
      iconAsset: 'assets/toolchain/go.png',
    ),
    ToolchainId.rust: ToolchainDetail(
      description:
          'Rust compiler (rustc), Cargo package manager and the '
          'standard library for aarch64 — compiles fast, memory-safe '
          'native binaries entirely on-device.',
      history:
          'Rust was started by Graydon Hoare at Mozilla in 2006 and '
          'first released publicly in 2010; version 1.0 shipped in May '
          '2015. After Mozilla wound down its Rust team in 2020, '
          'stewardship passed to the Rust Foundation (founded 2021) and '
          'the worldwide contributor community. Rust is consistently '
          'ranked among the most loved programming languages in '
          'developer surveys.',
      websiteUrl: 'https://www.rust-lang.org',
      creator: 'Rust Foundation (created by Graydon Hoare at Mozilla)',
      license: 'MIT / Apache-2.0',
      iconAsset: 'assets/toolchain/rust.png',
    ),
    ToolchainId.bun: ToolchainDetail(
      description:
          'Bun is an all-in-one JavaScript/TypeScript runtime, '
          'bundler, transpiler and package manager — a fast drop-in '
          'accelerator for Node-style workloads inside the guest.',
      history:
          'Bun was created by Jarred Sumner (previously an engineer at '
          'Facebook) and first released in July 2022. Written in Zig '
          'around the JavaScriptCore engine, it pairs Node-compatible '
          'APIs with built-in tooling for files, servers and databases, '
          'and is developed by Oven, the company Sumner founded.',
      websiteUrl: 'https://bun.sh',
      creator: 'Oven (created by Jarred Sumner)',
      license: 'MIT',
      iconAsset: 'assets/toolchain/bun.png',
    ),
    ToolchainId.ruby: ToolchainDetail(
      description:
          'Ruby 2.7 interpreter with RubyGems — runs Ruby scripts, '
          'gems and classic Rails-era applications in the terminal.',
      history:
          'Ruby was designed by Yukihiro "Matz" Matsumoto in Japan; '
          'development began in February 1993 and Ruby 0.95 was '
          'released publicly in December 1995. Blending influences '
          'from Perl, Ada and Lisp with a focus on developer '
          'happiness, it spread worldwide with Ruby on Rails (2004). '
          'Matz remained chief designer for decades; development is '
          'now led by the Ruby core team and community.',
      websiteUrl: 'https://www.ruby-lang.org',
      creator: 'Yukihiro Matsumoto ("Matz")',
      license: 'Ruby License / BSD-2-Clause',
      iconAsset: 'assets/toolchain/ruby.png',
    ),
    ToolchainId.sqlite: ToolchainDetail(
      description:
          'SQLite 3 command-line shell and library — create, inspect '
          'and query embedded SQL databases, the same engine inside '
          'countless local-first apps and this app’s own stores.',
      history:
          'SQLite was designed by D. Richard Hipp (founder of Hwaci) '
          'and first released in August 2000 as a small embedded '
          'database library built around a single-file format. '
          'Maintained by the SQLite Consortium, it is estimated to be '
          'the most widely deployed database engine in the world — '
          'present in every Android phone, web browser and most '
          'operating systems.',
      websiteUrl: 'https://www.sqlite.org',
      creator: 'D. Richard Hipp / SQLite Consortium',
      license: 'Public domain',
      iconAsset: 'assets/toolchain/sqlite.png',
    ),
    ToolchainId.ffmpeg: ToolchainDetail(
      description:
          'FFmpeg + ffprobe for audio/video conversion, transcoding, '
          'trimming and media inspection across the toolkit '
          '(documents, slides and terminal media work).',
      history:
          'FFmpeg was founded in 2000 by Fabrice Bellard (under the '
          'pseudonym Gerard Lantau) as a small set of audio/video '
          'tools. It grew into the de-facto open-source multimedia '
          'framework through hundreds of contributors, with Michael '
          'Niedermayer as long-time maintainer. The bundled build is '
          'the community BtbN GPL static build for linux/arm64.',
      websiteUrl: 'https://ffmpeg.org',
      creator: 'FFmpeg project (founded by Fabrice Bellard)',
      license: 'GPLv3 (this build)',
      iconAsset: 'assets/toolchain/ffmpeg.png',
    ),
  };

  static ToolchainDetail detailOf(ToolchainId id) =>
      toolchainDetails[id] ??
      const ToolchainDetail(
        description: '',
        history: '',
        websiteUrl: '',
        creator: '',
        license: '',
      );

  /// System binaries that satisfy each stack on desktop ("host mode").
  /// The PRoot rootfs is ARM64-only, so Windows/macOS/Linux desktops use
  /// the toolchains already on PATH instead of downloading anything.
  /// Probed in order; the first binary that answers `--version` wins.
  static const hostProbes = <ToolchainId, List<String>>{
    ToolchainId.core: ['bash'],
    ToolchainId.node: ['node'],
    ToolchainId.python: ['python3', 'python'],
    ToolchainId.android: ['javac', 'java'],
    ToolchainId.cpp: ['gcc', 'clang', 'cc'],
    ToolchainId.php: ['php'],
    ToolchainId.go: ['go'],
    ToolchainId.rust: ['cargo', 'rustc'],
    ToolchainId.bun: ['bun'],
    ToolchainId.ruby: ['ruby'],
    ToolchainId.sqlite: ['sqlite3'],
    ToolchainId.ffmpeg: ['ffmpeg'],
  };

  /// Companion binaries reported alongside the probe (advisory only —
  /// a missing one downgrades the note, never the readiness).
  static const hostCompanions = <ToolchainId, List<String>>{
    ToolchainId.core: ['git', 'tar'],
    ToolchainId.node: ['npm', 'npx'],
    ToolchainId.python: ['pip3', 'pip'],
    ToolchainId.android: ['java'],
    ToolchainId.cpp: ['g++', 'make', 'cmake'],
    ToolchainId.php: ['composer'],
    ToolchainId.go: ['gofmt'],
    ToolchainId.rust: ['rustc'],
    ToolchainId.bun: [],
    ToolchainId.ruby: ['gem'],
    ToolchainId.sqlite: [],
    ToolchainId.ffmpeg: ['ffprobe'],
  };

  /// Full download URL for [bundle] under [baseUrl].
  static String bundleUrl(String baseUrl, RuntimeBundle bundle) {
    final base = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return '$base/${bundle.fileName}';
  }

  /// Sidecar checksum URL (`<file>.sha256`).
  static String checksumUrl(String baseUrl, RuntimeBundle bundle) =>
      '${bundleUrl(baseUrl, bundle)}.sha256';

  /// Join [entry] (tar member) under [root]. Returns null when the member
  /// would escape the root (absolute path, `..`, drive letter). Pure.
  /// Strict variant (rejects ANY `..`): kept for jail checks. Tar
  /// validation uses [unsafeMemberReason], which understands symlinks.
  static String? safeJoin(String root, String entry) {
    var p = entry.replaceAll('\\', '/');
    while (p.startsWith('/')) {
      p = p.substring(1);
    }
    if (p.isEmpty) return null;
    if (RegExp(r'^[A-Za-z]:').hasMatch(p)) return null;
    final parts = <String>[];
    for (final seg in p.split('/')) {
      final s = seg.trim();
      if (s.isEmpty || s == '.') continue;
      if (s == '..') return null;
      parts.add(s);
    }
    if (parts.isEmpty) return null;
    final sep = root.endsWith('/') || root.endsWith('\\') ? '' : '/';
    return '$root$sep${parts.join('/')}';
  }

  /// Human byte count (`1.5 GB`). Pure.
  static String formatBytes(num bytes) {
    if (bytes < 0) return '—';
    if (bytes < 1024) return '${bytes.toInt()} B';
    const units = ['KB', 'MB', 'GB', 'TB'];
    var v = bytes.toDouble() / 1024;
    var u = 0;
    while (v >= 1024 && u < units.length - 1) {
      v /= 1024;
      u++;
    }
    return '${v.toStringAsFixed(v >= 100 ? 0 : 1)} ${units[u]}';
  }

  /// Split a `tar -t` member line into path + link target. Toybox and GNU
  /// list symlinks as `<path> -> <target>` — the old guard fed the whole
  /// line to [safeJoin] and blocked legit distro links (e.g. Ubuntu's
  /// `doc/mount/examples/fstab -> ../../util-linux/…`). Pure.
  static ({String path, String? target}) splitTarMember(String raw) {
    final i = raw.indexOf(' -> ');
    if (i < 0) return (path: raw.trim(), target: null);
    return (
      path: raw.substring(0, i).trim(),
      target: raw.substring(i + 4).trim(),
    );
  }

  /// Lexically resolve [path] under [root], popping `..` segments.
  /// Returns null on escape (leading/`..`-past-root), absolute paths and
  /// drive letters. No I/O — dangling links are fine. Pure.
  static String? resolveInside(String root, String path) {
    var p = path.replaceAll('\\', '/');
    while (p.startsWith('/')) {
      p = p.substring(1);
    }
    if (p.isEmpty) return null;
    if (RegExp(r'^[A-Za-z]:').hasMatch(p)) return null;
    final parts = <String>[];
    for (final seg in p.split('/')) {
      final s = seg.trim();
      if (s.isEmpty || s == '.') continue;
      if (s == '..') {
        if (parts.isEmpty) return null;
        parts.removeLast();
        continue;
      }
      parts.add(s);
    }
    if (parts.isEmpty) return null;
    final sep = root.endsWith('/') || root.endsWith('\\') ? '' : '/';
    return '$root$sep${parts.join('/')}';
  }

  /// Validate one `tar -t` member line. Returns null when safe, else a
  /// human reason. Entry paths must stay in root (lexical `..` allowed
  /// while it resolves inside). Symlink targets: relative ones resolve
  /// against the link's directory; absolute ones (`/usr/bin/…`, normal
  /// in distro rootfs) resolve against the guest root, since proot maps
  /// them inside at runtime. Hash-pinned bundles are the real trust
  /// anchor; this stops corrupt archives from writing outside. Pure.
  static String? unsafeMemberReason(String root, String rawMember) {
    final split = splitTarMember(rawMember);
    if (resolveInside(root, split.path) == null) {
      return 'escapes the runtime: ${split.path}';
    }
    final target = split.target;
    if (target != null && target.isNotEmpty) {
      String rel;
      if (target.startsWith('/')) {
        rel = target;
      } else {
        final dir = split.path.contains('/')
            ? split.path.substring(0, split.path.lastIndexOf('/'))
            : '';
        rel = dir.isEmpty ? target : '$dir/$target';
      }
      if (resolveInside(root, rel) == null) {
        return 'link escapes the runtime: ${split.path} -> $target';
      }
    }
    return null;
  }
}
