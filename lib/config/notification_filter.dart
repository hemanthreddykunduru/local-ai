/// Editable notification filter & monitored apps configuration.
///
/// Edit this file anytime to:
/// 1. Add or remove monitored apps in [kMonitoredApps].
/// 2. Edit promotional / OTP keywords in [kPromotionalKeywords].
/// 3. Edit public social-media noise keywords in [kPublicSocialNoiseKeywords].
/// 4. Edit personal mention / direct-message hints in [kPersonalMentionKeywords].
/// 5. Edit payment send/receive keywords in [kPaymentKeywords].
library;

class MonitoredApp {
  const MonitoredApp({
    required this.id,
    required this.label,
    required this.description,
    required this.packageHints,
    this.defaultEnabled = true,
  });

  final String id;
  final String label;
  final String description;

  /// Lowercase package names or substrings matched against Android package names.
  /// EDIT HERE to add more OEM package names in the future.
  final List<String> packageHints;

  final bool defaultEnabled;

  bool matchesPackage(String pkg) {
    final lower = pkg.toLowerCase();
    return packageHints.any(
      (hint) => lower == hint || lower.contains(hint),
    );
  }
}

/// EDIT HERE: Add or remove apps shown in the "Apps" tab.
const List<MonitoredApp> kMonitoredApps = [
  MonitoredApp(
    id: 'whatsapp',
    label: 'WhatsApp',
    description: 'Personal chats, replies, and mentions (WhatsApp & Business)',
    packageHints: ['com.whatsapp', 'com.whatsapp.w4b', 'whatsapp'],
  ),
  MonitoredApp(
    id: 'instagram',
    label: 'Instagram',
    description: 'DMs and mentions only (skips public posts/reels/trending)',
    packageHints: ['com.instagram.android', 'instagram'],
  ),
  MonitoredApp(
    id: 'sms',
    label: 'SMS / Messages',
    description: 'Personal SMS & payment alerts (skips promos & OTPs)',
    packageHints: [
      'com.google.android.apps.messaging',
      'com.android.mms',
      'com.samsung.android.messaging',
      'com.oneplus.mms',
      'com.coloros.mms',
      'com.miui.mms',
      'com.nothing.mms',
      '.messaging',
      '.mms',
    ],
  ),
  MonitoredApp(
    id: 'gmail',
    label: 'Gmail',
    description: 'Personal emails and payment receipts (skips promos/newsletters)',
    packageHints: ['com.google.android.gm'],
  ),
  MonitoredApp(
    id: 'payments',
    label: 'Payments / UPI',
    description: 'Money sent & received alerts (GPay, PhonePe, Paytm, BHIM, Banks)',
    packageHints: [
      'com.google.android.apps.nbu.paisa.user', // Google Pay
      'com.phonepe.app', // PhonePe
      'net.one97.paytm', // Paytm
      'in.org.npci.upiapp', // BHIM
      'com.dreamplug.androidapp', // CRED
    ],
  ),
];

/// EDIT HERE: Promotional, marketing, and OTP keywords to ALWAYS ignore.
const List<String> kPromotionalKeywords = [
  'unsubscribe',
  '% off',
  'flat rs',
  'cashback offer',
  'promo code',
  'coupon',
  'limited time offer',
  'flash sale',
  'mega sale',
  'shop now',
  'buy now',
  'order now',
  'claim now',
  'redeem now',
  'sponsored',
  'advertisement',
  'special offer',
  'exclusive deal',
  'discount',
  'free delivery',
  'newsletter',
  'pre-approved loan',
  'instant loan',
  'win cash',
  'lottery',
  'jackpot',
  'verify your otp',
  'one time password',
  'your otp is',
];

/// EDIT HERE: Public / broadcast social-media noise NOT directed to the user.
/// Notifications matching these are skipped UNLESS they also mention the user
/// or match a payment event.
const List<String> kPublicSocialNoiseKeywords = [
  'posted a photo',
  'posted a video',
  'shared a post',
  'shared a reel',
  'added to their story',
  'started a live video',
  'is live now',
  'suggested for you',
  'trending now',
  'recommended for you',
  'new reel',
  'popular near you',
  'broadcast channel',
  'follow suggestion',
  'you may know',
  'liked a post',
];

/// EDIT HERE: Personal / mention indicators. If a social notification contains
/// any of these, it IS considered relevant to the user and is kept.
const List<String> kPersonalMentionKeywords = [
  '@',
  'mentioned you',
  'tagged you',
  'replied to you',
  'replied to your',
  'sent you a message',
  'direct message',
  'dm',
  'commented on your',
];

/// EDIT HERE: Payment send / receive keywords. Non-promotional payment
/// notifications matching any of these are ALWAYS kept.
const List<String> kPaymentKeywords = [
  'debited',
  'credited',
  'paid',
  'received',
  'sent you',
  'payment successful',
  'payment of',
  'transferred',
  'transaction',
  'upi',
  'neft',
  'imps',
  'rtgs',
  'a/c',
  'account credited',
  'account debited',
  'rs.',
  'inr',
  '₹',
  '\$',
];

/// Returns the [MonitoredApp] matching [pkg], or null if not in [kMonitoredApps].
MonitoredApp? findMonitoredApp(String pkg) {
  for (final app in kMonitoredApps) {
    if (app.matchesPackage(pkg)) return app;
  }
  return null;
}

/// Boolean operator joining consecutive terms in an [ExclusionRule].
enum FilterOperator { and, or }

/// A single term inside an [ExclusionRule].
class ExclusionTerm {
  const ExclusionTerm({
    required this.word,
    this.operator = FilterOperator.or,
  });

  final String word;

  /// Operator connecting the previous term to this term (ignored for index 0).
  final FilterOperator operator;

  Map<String, dynamic> toJson() => {
    'word': word,
    'op': operator.name,
  };

  factory ExclusionTerm.fromJson(Map<String, dynamic> json) => ExclusionTerm(
    word: (json['word'] ?? '').toString(),
    operator: (json['op'] ?? 'or') == 'and'
        ? FilterOperator.and
        : FilterOperator.or,
  );
}

/// A user-defined compound exclusion rule with AND / OR terms, scoped to
/// either all apps ([appIds] empty) or specific app IDs.
///
/// Example: `EMI AND payment OR money` applied to `WhatsApp, Gmail`.
class ExclusionRule {
  const ExclusionRule({
    required this.id,
    required this.terms,
    this.appIds = const [],
  });

  final String id;
  final List<ExclusionTerm> terms;

  /// Empty list means **All Apps**.
  final List<String> appIds;

  bool appliesToApp(String appId, {String? appLabel}) {
    if (appIds.isEmpty) return true;
    final lowerId = appId.toLowerCase();
    final lowerLabel = (appLabel ?? '').toLowerCase();
    return appIds.any((id) {
      final target = id.toLowerCase();
      return target == lowerId ||
          (lowerLabel.isNotEmpty &&
              (lowerLabel == target || lowerLabel.contains(target)));
    });
  }

  /// Evaluates the boolean expression with standard precedence:
  /// `AND` binds tighter than `OR`, so `A AND B OR C` == `(A AND B) OR C`.
  bool matchesText(String text) {
    final validTerms = terms
        .where((t) => t.word.trim().isNotEmpty)
        .toList();
    if (validTerms.isEmpty) return false;

    final lower = text.toLowerCase();
    var orResult = false;
    var andGroup = lower.contains(validTerms.first.word.trim().toLowerCase());

    for (var i = 1; i < validTerms.length; i++) {
      final term = validTerms[i];
      final hit = lower.contains(term.word.trim().toLowerCase());
      if (term.operator == FilterOperator.and) {
        andGroup = andGroup && hit;
      } else {
        orResult = orResult || andGroup;
        andGroup = hit;
      }
    }

    return orResult || andGroup;
  }

  String toDisplayExpression() {
    final validTerms = terms
        .where((t) => t.word.trim().isNotEmpty)
        .toList();
    if (validTerms.isEmpty) return '';
    final buffer = StringBuffer(validTerms.first.word.trim());
    for (var i = 1; i < validTerms.length; i++) {
      final op = validTerms[i].operator == FilterOperator.and ? 'AND' : 'OR';
      buffer.write(' $op ${validTerms[i].word.trim()}');
    }
    return buffer.toString();
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'terms': terms.map((t) => t.toJson()).toList(),
    'appIds': appIds,
  };

  factory ExclusionRule.fromJson(Map<String, dynamic> json) => ExclusionRule(
    id: (json['id'] ?? '').toString(),
    terms: ((json['terms'] as List?) ?? const [])
        .whereType<Map>()
        .map((m) => ExclusionTerm.fromJson(Map<String, dynamic>.from(m)))
        .toList(),
    appIds: ((json['appIds'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList(),
  );
}

/// Decides whether a notification should be saved into personal memory.
///
/// Rules:
/// 1. App must be enabled in [enabledAppIds].
/// 2. Always skip notifications matching user-defined [customExcludedWords]
///    or compound [exclusionRules].
/// 3. Always skip promotional / marketing / OTP notifications.
/// 4. Always keep non-promotional payment send/receive alerts.
/// 5. Keep personal messages, replies, and mentions (`@`, "mentioned you", etc.).
/// 6. Skip public social-media noise ("posted a photo", "is live now", etc.).
bool shouldSaveNotification({
  required String packageName,
  required String title,
  required String body,
  required Set<String> enabledAppIds,
  List<String> customExcludedWords = const [],
  List<ExclusionRule> exclusionRules = const [],
}) {
  final app = findMonitoredApp(packageName);
  if (app == null || !enabledAppIds.contains(app.id)) return false;

  final text = '$title $body'.toLowerCase();
  if (text.trim().isEmpty) return false;

  // Rule 1b: Skip user-defined excluded words / phrases (from Apps tab).
  for (final word in customExcludedWords) {
    final trimmed = word.trim().toLowerCase();
    if (trimmed.isNotEmpty && text.contains(trimmed)) return false;
  }

  // Rule 1c: Skip compound AND/OR exclusion rules matching this app.
  for (final rule in exclusionRules) {
    if (rule.appliesToApp(app.id, appLabel: app.label) &&
        rule.matchesText(text)) {
      return false;
    }
  }

  // Rule 2: Skip promos & OTPs.
  if (kPromotionalKeywords.any(text.contains)) return false;

  // Rule 3: Always keep non-promotional payment send/receive alerts.
  if (kPaymentKeywords.any(text.contains)) return true;

  // Rule 4: Always keep messages that mention/tag/reply directly to the user.
  if (kPersonalMentionKeywords.any(text.contains)) return true;

  // Rule 5: Skip public social-media broadcast noise.
  if (kPublicSocialNoiseKeywords.any(text.contains)) return false;

  return true;
}
