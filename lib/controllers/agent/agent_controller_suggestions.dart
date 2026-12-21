/// CubicWeb Builder feature file: agent_controller_suggestions
part of '../agent_controller.dart';

/// Smart suggestion chips + verify-verdict parsing (pure).
/// Contextual quick-action chips for the chat composer. Pure so the
/// rules are unit-testable: suggestions derive from the project topic,
/// name, framework, file inventory, error state, and what the user last
/// asked — never a fixed demo list.
List<String> suggestionChipsFor({
  required String topic,
  required String projectName,
  required String framework,
  required int fileCount,
  required List<String> filePaths,
  required bool hasError,
  required String lastUserText,
  bool hasProject = true,
}) {
  if (!hasProject) {
    return const [
      'Build a modern landing page',
      'Create a crypto dashboard',
      'Build a developer portfolio',
      'Create a minimalist blog',
    ];
  }
  final list = <String>[];
  void add(String s) {
    if (s.trim().isEmpty || list.contains(s)) return;
    list.add(s);
  }

  final hay = '$topic $projectName'.toLowerCase();
  final last = lastUserText.toLowerCase();
  final paths = filePaths.join(' ').toLowerCase();
  bool hasPath(String needle) => paths.contains(needle);

  // 1) Broken preview beats everything.
  if (hasError) add('Fix all console and preview errors');

  // 2) Topic-aware suggestions (first matching category wins).
  const topicRules = <(List<String>, List<(String, String)>)>[
    (
      ['coffee', 'cafe', 'restaurant', 'bakery', 'pizza', 'food', 'recipe', 'menu'],
      [
        ('Add a menu section with prices and photos', 'menu'),
        ('Show opening hours and location with a map', 'location'),
      ],
    ),
    (
      ['shop', 'store', 'ecommerce', 'e-commerce', 'cart', 'fashion', 'clothing'],
      [
        ('Add a product grid with prices and ratings', 'product'),
        ('Add a sliding shopping cart drawer', 'cart'),
      ],
    ),
    (
      ['portfolio', 'photographer', 'designer', 'freelancer', 'photography'],
      [
        ('Add a projects showcase grid with filters', 'project'),
        ('Add a services section with packages', 'service'),
      ],
    ),
    (
      ['blog', 'news', 'magazine', 'article', 'journal'],
      [
        ('Add a newsletter signup section', 'newsletter'),
        ('Add a popular posts sidebar', 'sidebar'),
      ],
    ),
    (
      ['dashboard', 'admin', 'analytics', 'crm', 'saas metrics'],
      [
        ('Add stat cards with trend indicators', 'stat'),
        ('Add a notifications panel', 'notification'),
      ],
    ),
    (
      ['gym', 'fitness', 'yoga', 'health', 'clinic', 'doctor', 'medical'],
      [
        ('Add a class schedule table', 'schedule'),
        ('Add trainer or doctor profiles', 'profile'),
      ],
    ),
    (
      ['travel', 'hotel', 'tour', 'booking', 'vacation'],
      [
        ('Add destination cards with prices', 'destination'),
        ('Add a booking form with date picker', 'booking'),
      ],
    ),
    (
      ['music', 'podcast', 'audio', 'band'],
      [
        ('Add an audio player section', 'player'),
        ('Add an episodes or tracks list', 'episode'),
      ],
    ),
    (
      ['real estate', 'property', 'realtor'],
      [
        ('Add property listings with prices', 'listing'),
        ('Add a mortgage calculator', 'mortgage'),
      ],
    ),
    (
      ['education', 'course', 'school', 'academy', 'learn'],
      [
        ('Add course cards with levels and prices', 'course'),
        ('Add instructor profiles', 'instructor'),
      ],
    ),
    (
      ['landing', 'startup', 'saas', 'business', 'agency', 'company', 'productivity'],
      [
        ('Add a pricing section with 3 tiers', 'pric'),
        ('Add customer testimonials', 'testimon'),
      ],
    ),
  ];
  for (final (keywords, suggestions) in topicRules) {
    if (keywords.any(hay.contains)) {
      for (final (text, pathNeedle) in suggestions) {
        if (!hasPath(pathNeedle)) add(text);
      }
      break;
    }
  }

  // 2b) One-file projects should graduate to separate files.
  if (paths.contains('index.html') && !hasPath('.css') && !hasPath('.js')) {
    add('Split CSS and JS into separate files');
  }

  // 3) Chat-aware: don't re-suggest what the user just asked for.
  final askedDark = last.contains('dark');
  final askedResponsive = last.contains('responsive') || last.contains('mobile');
  if (askedDark) {
    add('Switch back to a light theme');
  } else if (!hay.contains('dark mode')) {
    add('Add a dark mode toggle');
  }
  if (!askedResponsive) add('Make it fully responsive');
  if (!last.contains('ui') && !last.contains('design') && !last.contains('style')) {
    add('Improve the UI styling');
  }

  // 4) Small projects get foundational sections first.
  if (fileCount < 5 && !hasPath('contact')) {
    add('Add a contact section');
  }

  // 5) Framework-shaped suggestions.
  final f = framework.toLowerCase();
  if (f.contains('react') || f.contains('next')) {
    add('Add scroll-triggered animations');
    add('Extract repeating sections into components');
  } else {
    if (!hasPath('nav') && !hasPath('header')) {
      add('Add a sticky navigation bar');
    }
    if (!hasPath('footer')) add('Add a footer with social links');
  }

  // 6) Finishing touches.
  add('Polish the typography');
  if (!last.contains('error') && !last.contains('fix')) {
    add('Add subtle glassmorphism styles');
  }

  return list.take(8).toList();
}

/// Parses a Browser Automation verdict reply into a list of visual
/// issues (empty = page OK). Tolerates prose around the JSON object.
List<String> parseVerifyVerdict(String raw) {
  try {
    final s = raw.indexOf('{');
    final e = raw.lastIndexOf('}');
    if (s >= 0 && e > s) {
      final j = jsonDecode(raw.substring(s, e + 1));
      if (j is Map) {
        final issues = j['issues'];
        if (issues is List && issues.isNotEmpty) {
          return issues.map((x) => x.toString()).take(5).toList();
        }
        if (j['ok'] == true) return const [];
      }
    }
  } catch (_) {}
  final lower = raw.toLowerCase();
  if (lower.contains('"ok"') && lower.contains('false')) {
    return const ['Visual issues detected in the preview screenshot'];
  }
  return const [];
}
