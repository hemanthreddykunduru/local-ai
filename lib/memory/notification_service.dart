import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/notification_filter.dart';
import 'storage_manager.dart';

/// Bridges Flutter with Android's `PersonalNotificationListener` service.
///
/// Filtering rules live in `lib/config/notification_filter.dart` so they can
/// be edited easily in one place. Enabled apps are persisted via
/// [SharedPreferences] and toggled in the **Apps** tab.
class NotificationCaptureService {
  NotificationCaptureService({required this.storageManager});

  static const MethodChannel _channel = MethodChannel(
    'agent_local/notifications',
  );
  static const EventChannel _eventsChannel = EventChannel(
    'agent_local/notifications_events',
  );

  /// Emits immediately whenever Android's [PersonalNotificationListener]
  /// captures a new non-promotional notification (zero polling).
  Stream<void> get onNotificationReceived {
    if (!isSupported) return const Stream.empty();
    return _eventsChannel.receiveBroadcastStream().map((_) {});
  }
  static const String _enabledAppsPrefKey = 'notification_enabled_app_ids';
  static const String _excludedWordsPrefKey =
      'notification_custom_excluded_words';
  static const String _exclusionRulesPrefKey =
      'notification_compound_exclusion_rules';

  final MemoryStorageManager storageManager;

  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<bool> isPermissionGranted() async {
    if (!isSupported) return false;
    try {
      final granted = await _channel.invokeMethod<bool>('isPermissionGranted');
      return granted ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> openPermissionSettings() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('openPermissionSettings');
    } on PlatformException {
      // Ignored gracefully on unsupported devices.
    } on MissingPluginException {
      // Ignored gracefully in tests / non-Android builds.
    }
  }

  /// Loads the user's enabled app IDs (defaults to all apps with
  /// `defaultEnabled == true` in `kMonitoredApps`).
  Future<Set<String>> getEnabledAppIds() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_enabledAppsPrefKey);
    if (saved == null) {
      return kMonitoredApps
          .where((a) => a.defaultEnabled)
          .map((a) => a.id)
          .toSet();
    }
    return saved.toSet();
  }

  Future<void> setEnabledAppIds(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_enabledAppsPrefKey, ids.toList());
  }

  Future<List<String>> getExcludedWords() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_excludedWordsPrefKey) ?? const [];
  }

  Future<void> setExcludedWords(List<String> words) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_excludedWordsPrefKey, words);
  }

  Future<List<ExclusionRule>> getExclusionRules() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_exclusionRulesPrefKey) ?? const [];
    final rules = <ExclusionRule>[];
    for (final entry in raw) {
      try {
        final decoded = jsonDecode(entry);
        if (decoded is Map<String, dynamic>) {
          rules.add(ExclusionRule.fromJson(decoded));
        }
      } catch (_) {}
    }
    return rules;
  }

  Future<void> setExclusionRules(List<ExclusionRule> rules) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = rules.map((r) => jsonEncode(r.toJson())).toList();
    await prefs.setStringList(_exclusionRulesPrefKey, encoded);
  }

  /// Checks all existing pending `.txt` files against [customExcludedWords]
  /// and [exclusionRules], deleting any file that matches an exclusion filter.
  /// Returns the number of deleted files.
  Future<int> pruneExistingPendingFiles({
    List<String>? customExcludedWords,
    List<ExclusionRule>? exclusionRules,
  }) async {
    final words = customExcludedWords ?? await getExcludedWords();
    final rules = exclusionRules ?? await getExclusionRules();
    if (words.isEmpty && rules.isEmpty) return 0;

    final pending = await storageManager.listPendingFiles();
    var removed = 0;

    for (final file in pending) {
      try {
        final plaintext = await storageManager.readDecryptedFile(file);
        final parsed = MemoryStorageManager.parseDataFile(
          plaintext,
          file.uri.pathSegments.last,
        );
        final bodyLower = parsed.body.toLowerCase();
        final matchedApp = findMonitoredApp(parsed.source);
        final appId = matchedApp?.id ?? parsed.source;

        var shouldRemove = false;
        for (final w in words) {
          final trimmed = w.trim().toLowerCase();
          if (trimmed.isNotEmpty && bodyLower.contains(trimmed)) {
            shouldRemove = true;
            break;
          }
        }
        if (!shouldRemove) {
          for (final rule in rules) {
            if (rule.appliesToApp(appId, appLabel: parsed.source) &&
                rule.matchesText(bodyLower)) {
              shouldRemove = true;
              break;
            }
          }
        }

        if (shouldRemove && await file.exists()) {
          await file.delete();
          removed++;
        }
      } catch (_) {}
    }

    if (removed > 0) {
      await storageManager.appendLog(
        'Pruned $removed pending file(s) matching exclusion filters.',
      );
    }
    return removed;
  }

  /// Queries all launchable apps installed on the Android device so the user
  /// can select/deselect any app in the **Apps** tab.
  Future<List<MonitoredApp>> getInstalledApps() async {
    if (!isSupported) return const [];
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('getInstalledApps');
      if (raw == null || raw.isEmpty) return const [];
      final apps = <MonitoredApp>[];
      for (final item in raw) {
        if (item is! Map) continue;
        final pkg = (item['package'] ?? '').toString().trim();
        final label = (item['label'] ?? pkg).toString().trim();
        if (pkg.isEmpty) continue;
        apps.add(
          MonitoredApp(
            id: pkg,
            label: label.isNotEmpty ? label : pkg,
            description: pkg,
            packageHints: [pkg.toLowerCase()],
            defaultEnabled: false,
          ),
        );
      }
      return apps;
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }

  /// Pulls queued notifications from Android, applies the editable rules in
  /// `lib/config/notification_filter.dart`, writes accepted items as
  /// AES-256-GCM encrypted `.txt` files in `PersonalAI/data/pending/`, and
  /// returns the created files.
  Future<List<File>> syncCapturedNotifications() async {
    if (!isSupported) return const [];
    final List<dynamic>? rawItems;
    try {
      rawItems = await _channel.invokeMethod<List<dynamic>>(
        'getPendingNotifications',
      );
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }

    if (rawItems == null || rawItems.isEmpty) return const [];

    final enabledAppIds = await getEnabledAppIds();
    if (enabledAppIds.isEmpty) return const [];
    final excludedWords = await getExcludedWords();
    final exclusionRules = await getExclusionRules();

    final createdFiles = <File>[];
    for (final item in rawItems) {
      if (item is! Map) continue;
      final pkg = (item['package'] ?? '').toString().trim();
      final app = (item['app'] ?? 'Notification').toString().trim();
      final title = (item['title'] ?? '').toString().trim();
      final body = (item['body'] ?? '').toString().trim();
      final tsRaw = (item['timestamp'] ?? '').toString().trim();

      if (title.isEmpty && body.isEmpty) continue;
      if (!shouldSaveNotification(
        packageName: pkg,
        title: title,
        body: body,
        enabledAppIds: enabledAppIds,
        customExcludedWords: excludedWords,
        exclusionRules: exclusionRules,
      )) {
        continue;
      }

      final combined = title.isNotEmpty && body.isNotEmpty
          ? '$title\n$body'
          : (title.isNotEmpty ? title : body);
      final parsedTime = DateTime.tryParse(tsRaw);

      final file = await storageManager.writeEncryptedPendingFile(
        source: app.isEmpty ? 'Notification' : app,
        body: combined,
        timestamp: parsedTime,
      );
      createdFiles.add(file);
    }

    return createdFiles;
  }
}
