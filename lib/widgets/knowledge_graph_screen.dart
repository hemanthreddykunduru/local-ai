import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/notification_filter.dart';
import '../memory/encryption_service.dart';
import '../memory/background_process_controller.dart';
import '../memory/kg_service.dart';
import '../memory/knowledge_extractor.dart';
import '../memory/local_embedder.dart';
import '../memory/models.dart';
import '../memory/notification_service.dart';
import '../memory/storage_manager.dart';
import 'neo4j_graph_view.dart';
import 'system_usage_gauge.dart';

/// Viewing & management interface for the encrypted local Knowledge Graph,
/// user files (import, process to KG, store as embeddings, delete), and
/// stored embedding chunks.
class KnowledgeGraphScreen extends StatefulWidget {
  const KnowledgeGraphScreen({
    super.key,
    required this.kgService,
    this.notificationService,
    required this.onRunExtraction,
    this.onRunInFileSession,
    required this.onProcessAllData,
    required this.canProcess,
  });

  final KgService kgService;
  final NotificationCaptureService? notificationService;
  final Future<String> Function(String extractionPrompt) onRunExtraction;
  final LlmSessionRunner? onRunInFileSession;
  final Future<ProcessReport?> Function() onProcessAllData;
  final bool canProcess;

  @override
  State<KnowledgeGraphScreen> createState() => _KnowledgeGraphScreenState();
}

class _KnowledgeGraphScreenState extends State<KnowledgeGraphScreen> {
  bool _isLoading = true;
  bool _isProcessing = false;
  String? _statusMessage;

  List<MemoryEntity> _entities = const [];
  List<MemoryRelationship> _relationships = const [];
  List<MemoryFact> _facts = const [];
  List<MemoryEmbedding> _embeddings = const [];
  List<MemorySource> _sources = const [];
  List<File> _pendingFiles = const [];
  List<File> _failedFiles = const [];
  final Set<int> _selectedEmbeddingIds = {};
  bool _isEmbeddingSelectionMode = false;

  final Set<String> _selectedFilePaths = {};
  bool _isFileSelectionMode = false;
  final Set<String> _fileSourceFilters = {};

  static const String _prefAutoEmbedKey = 'auto_embed_uploaded_files';
  static const String _prefAutoChunkKgKey = 'auto_chunk_embeddings_to_kg';
  static const String _prefAutoSyncNotifKey = 'auto_sync_notifications';

  bool _autoEmbedUploads = false;
  bool _autoChunkToKg = false;
  bool _autoSyncNotifications = false;
  int _lastKnownFileCount = 0;
  double? _processingProgress;
  String? _activeProcessTab; // 'files' or 'embeddings'
  bool _notifPermissionGranted = false;
  bool _cancelKgProcessing = false;
  Set<String> _enabledAppIds = kMonitoredApps
      .where((a) => a.defaultEnabled)
      .map((a) => a.id)
      .toSet();
  List<MonitoredApp> _allApps = List<MonitoredApp>.from(kMonitoredApps);
  List<String> _excludedWords = const [];
  List<ExclusionRule> _exclusionRules = const [];
  final TextEditingController _excludedWordController = TextEditingController();
  Timer? _liveNotifTimer;

  @override
  void initState() {
    super.initState();
    _syncFromBackgroundController();
    BackgroundProcessController.instance.addListener(
      _syncFromBackgroundController,
    );
    _loadPrefsAndNotifStatus();
    _loadAll();
    // Poll every 4 seconds while this screen is open so new WhatsApp/SMS/Gmail/
    // Instagram notifications appear live in the Files list.
    _liveNotifTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _syncNotificationsSilent(),
    );
  }

  void _syncFromBackgroundController() {
    if (!mounted) return;
    final proc = BackgroundProcessController.instance;
    if (proc.isKgOrEmbeddingBusy) {
      setState(() {
        _isProcessing = true;
        _activeProcessTab = proc.activeTab;
        _processingProgress = proc.progress;
        if (proc.statusMessage != null) {
          _statusMessage = proc.statusMessage;
        }
      });
    } else if (_isProcessing && !proc.isKgOrEmbeddingBusy) {
      setState(() {
        _isProcessing = false;
        _activeProcessTab = null;
        _processingProgress = null;
        if (proc.statusMessage != null) {
          _statusMessage = proc.statusMessage;
        }
      });
    }
  }

  @override
  void dispose() {
    BackgroundProcessController.instance.removeListener(
      _syncFromBackgroundController,
    );
    _liveNotifTimer?.cancel();
    _excludedWordController.dispose();
    super.dispose();
  }

  Future<void> _syncNotificationsSilent() async {
    final svc = widget.notificationService;
    if (svc == null || !svc.isSupported || _isProcessing) return;
    final granted = await svc.isPermissionGranted();
    if (!granted) return;
    final files = await svc.syncCapturedNotifications();
    if (!mounted || files.isEmpty) return;

    if (_autoEmbedUploads) {
      for (final file in files) {
        await widget.kgService.processSingleFileToEmbeddings(file);
      }
    }
    await _loadAll();
  }

  Future<void> _loadPrefsAndNotifStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final granted =
        await widget.notificationService?.isPermissionGranted() ?? false;
    final enabledApps =
        await widget.notificationService?.getEnabledAppIds() ??
        kMonitoredApps.where((a) => a.defaultEnabled).map((a) => a.id).toSet();
    final installed =
        await widget.notificationService?.getInstalledApps() ?? const [];
    final excludedWords =
        await widget.notificationService?.getExcludedWords() ?? const [];
    final exclusionRules =
        await widget.notificationService?.getExclusionRules() ?? const [];

    // Merge default monitored apps + all installed device apps (no duplicates).
    final merged = <MonitoredApp>[...kMonitoredApps];
    for (final app in installed) {
      final alreadyCovered = kMonitoredApps.any(
        (m) => m.matchesPackage(app.id),
      );
      if (!alreadyCovered) {
        merged.add(app);
      }
    }

    if (!mounted) return;
    setState(() {
      _autoEmbedUploads = prefs.getBool(_prefAutoEmbedKey) ?? false;
      _autoChunkToKg = prefs.getBool(_prefAutoChunkKgKey) ?? false;
      _autoSyncNotifications = prefs.getBool(_prefAutoSyncNotifKey) ?? false;
      _notifPermissionGranted = granted;
      _enabledAppIds = enabledApps;
      _allApps = merged;
      _excludedWords = excludedWords;
      _exclusionRules = exclusionRules;
    });
  }

  Future<void> _setAutoSyncNotifications(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefAutoSyncNotifKey, value);
    if (!mounted) return;
    setState(() {
      _autoSyncNotifications = value;
      _lastKnownFileCount = _pendingFiles.length;
    });
    if (value && _notifPermissionGranted && !_isProcessing) {
      await _syncNotifications();
    }
  }

  Future<void> _toggleMonitoredApp(String appId, bool enabled) async {
    final next = Set<String>.from(_enabledAppIds);
    if (enabled) {
      next.add(appId);
    } else {
      next.remove(appId);
    }
    setState(() => _enabledAppIds = next);
    await widget.notificationService?.setEnabledAppIds(next);
  }

  Future<void> _toggleAllApps(bool selectAll) async {
    final next = selectAll ? _allApps.map((a) => a.id).toSet() : <String>{};
    setState(() => _enabledAppIds = next);
    await widget.notificationService?.setEnabledAppIds(next);
  }

  Future<void> _setAutoEmbedUploads(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefAutoEmbedKey, value);
    if (!mounted) return;
    setState(() => _autoEmbedUploads = value);
    if (value && _pendingFiles.isNotEmpty && !_isProcessing) {
      await _autoProcessAllPendingToEmbeddings();
    }
  }

  void _requestCancel() {
    if (!_isProcessing) return;
    if (!_isProcessing &&
        !BackgroundProcessController.instance.isKgOrEmbeddingBusy) {
      return;
    }
    BackgroundProcessController.instance.requestCancel();
    setState(() {
      _cancelKgProcessing = true;
      _isProcessing = false;
      _activeProcessTab = null;
      _processingProgress = null;
      _statusMessage = 'Stopped.';
    });
    BackgroundProcessController.instance.finish(finalMessage: 'Stopped.');
  }

  Future<void> _autoProcessAllPendingToEmbeddings() async {
    if (_isProcessing || _pendingFiles.isEmpty) return;
    final files = List<File>.from(_pendingFiles);
    setState(() {
      _isProcessing = true;
      _cancelKgProcessing = false;
      _statusMessage = 'Auto-embedding ${files.length} pending file(s)...';
    });

    var totalChunks = 0;
    var processed = 0;
    var failed = 0;
    for (final file in files) {
      if (_cancelKgProcessing) break;
      try {
        final res = await widget.kgService.processSingleFileToEmbeddings(file);
        if (_cancelKgProcessing) break;
        totalChunks += res.chunksAdded;
        processed++;
      } catch (_) {
        failed++;
      }
    }

    if (!mounted) return;
    final wasCancelled = _cancelKgProcessing;
    setState(() {
      _isProcessing = false;
      _cancelKgProcessing = false;
      _statusMessage = wasCancelled
          ? 'Stopped after $processed/${files.length} file(s).'
          : 'Auto-embedded $processed/${files.length} file(s) '
                '(+$totalChunks chunk(s)'
                '${failed > 0 ? ', $failed failed' : ''}).';
    });
    await _loadAll();

    if (!wasCancelled &&
        _autoChunkToKg &&
        _embeddings.isNotEmpty &&
        widget.canProcess &&
        !_isProcessing) {
      await _processChunksToKg(List<MemoryEmbedding>.from(_embeddings));
    }
  }

  Future<void> _setAutoChunkToKg(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefAutoChunkKgKey, value);
    if (!mounted) return;
    setState(() => _autoChunkToKg = value);
    if (value &&
        _embeddings.isNotEmpty &&
        widget.canProcess &&
        !_isProcessing) {
      await _processChunksToKg(List<MemoryEmbedding>.from(_embeddings));
    }
  }

  Future<void> _syncNotifications() async {
    final svc = widget.notificationService;
    if (svc == null) return;
    final granted = await svc.isPermissionGranted();
    if (!mounted) return;
    setState(() => _notifPermissionGranted = granted);

    if (!granted) {
      await svc.openPermissionSettings();
      return;
    }

    final files = await svc.syncCapturedNotifications();
    final pruned = await svc.pruneExistingPendingFiles(
      customExcludedWords: _excludedWords,
      exclusionRules: _exclusionRules,
    );
    if (!mounted) return;
    if (files.isEmpty && pruned == 0) {
      setState(() {
        _statusMessage = 'No new non-promotional notifications found.';
      });
      return;
    }

    final prunedNote = pruned > 0
        ? ' • Removed $pruned file(s) matching filters'
        : '';

    if (_autoEmbedUploads && files.isNotEmpty) {
      var totalChunks = 0;
      for (final file in files) {
        final res = await widget.kgService.processSingleFileToEmbeddings(file);
        totalChunks += res.chunksAdded;
      }
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Captured ${files.length} notification(s) & auto-embedded '
            '+$totalChunks chunk(s)$prunedNote.';
      });
    } else {
      setState(() {
        _statusMessage = 'Captured ${files.length} notification(s)$prunedNote.';
      });
    }
    await _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _isLoading = true);
    try {
      final db = widget.kgService.database;
      final storage = widget.kgService.storageManager;
      final results = await Future.wait([
        db.getAllEntities(),
        db.getAllRelationships(),
        db.getAllFacts(),
        db.getAllEmbeddings(),
        db.getAllSources(),
        storage.listPendingFiles(),
        storage.listFailedFiles(),
      ]);
      if (!mounted) return;
      final nextPending = results[5] as List<File>;
      final prevCount = _lastKnownFileCount;
      final newCount = nextPending.length;
      final shouldAutoSync =
          _autoSyncNotifications &&
          _notifPermissionGranted &&
          !_isProcessing &&
          prevCount > 0 &&
          newCount > prevCount;
      _lastKnownFileCount = newCount;

      setState(() {
        _entities = results[0] as List<MemoryEntity>;
        _relationships = results[1] as List<MemoryRelationship>;
        _facts = results[2] as List<MemoryFact>;
        _embeddings = results[3] as List<MemoryEmbedding>;
        _sources = results[4] as List<MemorySource>;
        _pendingFiles = nextPending;
        _failedFiles = results[6] as List<File>;
        _isLoading = false;
      });
      if (shouldAutoSync) {
        unawaited(_syncNotificationsSilent());
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _statusMessage = 'Failed to load data: $e';
      });
    }
  }

  Future<void> _chooseKgProcessingMode(File file) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Process to Knowledge Graph'),
        content: const Text(
          'How do you want to extract entities and relationships from this file?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).pop('manual'),
            icon: const Icon(Icons.edit_note, size: 18),
            label: const Text('Manual'),
          ),
          FilledButton.icon(
            onPressed: widget.canProcess
                ? () => Navigator.of(context).pop('llm')
                : null,
            icon: const Icon(Icons.auto_awesome, size: 18),
            label: const Text('Use LLM'),
          ),
        ],
      ),
    );

    if (choice == 'llm') {
      await _handleProcessFileToKg(file);
    } else if (choice == 'manual') {
      await _handleManualProcessFileToKg(file);
    }
  }

  Future<ExtractedKnowledge?> _showManualKgReviewDialog({
    required String title,
    required String subtitle,
    required String text,
  }) async {
    final initial = KnowledgeExtractor.extractWithRules(text);
    final entities = List<ExtractedEntity>.from(initial.entities);
    final rels = List<ExtractedRelationship>.from(initial.relationships);

    const knownTypes = [
      'concept',
      'person',
      'project',
      'organization',
      'location',
      'date',
      'money',
      'role',
      'technology',
      'event',
      'product',
    ];

    Future<ExtractedEntity?> editEntityDialog(ExtractedEntity? existing) async {
      final nameCtrl = TextEditingController(text: existing?.name ?? '');
      var type = existing?.type ?? 'concept';
      if (!knownTypes.contains(type)) type = 'concept';
      final result = await showDialog<ExtractedEntity>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setS) => AlertDialog(
            title: Text(existing == null ? 'Add Entity' : 'Edit Entity'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Entity Name *',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(
                    labelText: 'Type',
                    isDense: true,
                  ),
                  items: [
                    for (final t in knownTypes)
                      DropdownMenuItem(value: t, child: Text(t)),
                  ],
                  onChanged: (v) {
                    if (v != null) setS(() => type = v);
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  final n = nameCtrl.text.trim();
                  if (n.isEmpty) return;
                  Navigator.of(ctx).pop(ExtractedEntity(name: n, type: type));
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      );
      nameCtrl.dispose();
      return result;
    }

    Future<ExtractedRelationship?> editRelDialog(
      ExtractedRelationship? existing,
    ) async {
      final sCtrl = TextEditingController(text: existing?.subject ?? '');
      final pCtrl = TextEditingController(
        text: existing?.predicate ?? 'related to',
      );
      final oCtrl = TextEditingController(text: existing?.object ?? '');
      final result = await showDialog<ExtractedRelationship>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            existing == null ? 'Add Relationship' : 'Edit Relationship',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: sCtrl,
                decoration: const InputDecoration(
                  labelText: 'Subject *',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: pCtrl,
                decoration: const InputDecoration(
                  labelText: 'Predicate *',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: oCtrl,
                decoration: const InputDecoration(
                  labelText: 'Object *',
                  isDense: true,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final s = sCtrl.text.trim();
                final pred = pCtrl.text.trim();
                final o = oCtrl.text.trim();
                if (s.isEmpty || pred.isEmpty || o.isEmpty) return;
                Navigator.of(ctx).pop(
                  ExtractedRelationship(subject: s, predicate: pred, object: o),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      );
      sCtrl.dispose();
      pCtrl.dispose();
      oCtrl.dispose();
      return result;
    }

    return showDialog<ExtractedKnowledge>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(subtitle, style: Theme.of(ctx).textTheme.labelSmall),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Text(
                        'Entities (${entities.length})',
                        style: Theme.of(ctx).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () async {
                          final added = await editEntityDialog(null);
                          if (added != null) setS(() => entities.add(added));
                        },
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add'),
                      ),
                    ],
                  ),
                  if (entities.isEmpty)
                    const Text(
                      'No entities detected. Tap Add to create one.',
                      style: TextStyle(fontSize: 12),
                    )
                  else
                    for (var i = 0; i < entities.length; i++)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(entities[i].name),
                        subtitle: Text(entities[i].type),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              onPressed: () async {
                                final updated = await editEntityDialog(
                                  entities[i],
                                );
                                if (updated != null) {
                                  setS(() => entities[i] = updated);
                                }
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 18),
                              onPressed: () => setS(() => entities.removeAt(i)),
                            ),
                          ],
                        ),
                      ),
                  const Divider(height: 16),
                  Row(
                    children: [
                      Text(
                        'Relationships (${rels.length})',
                        style: Theme.of(ctx).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () async {
                          final added = await editRelDialog(null);
                          if (added != null) setS(() => rels.add(added));
                        },
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add'),
                      ),
                    ],
                  ),
                  if (rels.isEmpty)
                    const Text(
                      'No relationships detected. Tap Add to create one.',
                      style: TextStyle(fontSize: 12),
                    )
                  else
                    for (var i = 0; i < rels.length; i++)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${rels[i].subject} — ${rels[i].predicate} → ${rels[i].object}',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              onPressed: () async {
                                final updated = await editRelDialog(rels[i]);
                                if (updated != null) {
                                  setS(() => rels[i] = updated);
                                }
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 18),
                              onPressed: () => setS(() => rels.removeAt(i)),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: (entities.isEmpty && rels.isEmpty)
                  ? null
                  : () {
                      final facts = [
                        for (final r in rels)
                          ExtractedFact(
                            entity: r.subject,
                            attribute: r.predicate,
                            value: r.object,
                            statement:
                                '${r.subject} ${r.predicate} ${r.object}.',
                          ),
                      ];
                      Navigator.of(ctx).pop(
                        ExtractedKnowledge(
                          entities: entities,
                          relationships: rels,
                          facts: facts,
                        ),
                      );
                    },
              child: const Text('Save to KG'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleManualProcessFileToKg(File file) async {
    final filename = p.basename(file.path);
    String body = '';
    String timestamp = DateTime.now().toIso8601String();
    String eventId = 'MANUAL_${DateTime.now().millisecondsSinceEpoch}';
    String source = 'Manual KG';
    try {
      final plaintext = await widget.kgService.storageManager.readDecryptedFile(
        file,
      );
      final parsed = MemoryStorageManager.parseDataFile(plaintext, filename);
      body = parsed.body;
      timestamp = parsed.timestamp;
      eventId = parsed.eventId;
      source = parsed.source;
    } catch (_) {}

    if (!mounted) return;
    final knowledge = await _showManualKgReviewDialog(
      title: 'Manual KG ($filename)',
      subtitle: 'Auto-detected from file • Edit, remove, or add items',
      text: body,
    );
    if (knowledge == null) return;

    try {
      await widget.kgService.database.saveExtractedKnowledge(
        knowledge: knowledge,
        sourceFile: ParsedDataFile(
          eventId: eventId,
          timestamp: timestamp,
          source: source,
          body: body,
          filename: filename,
        ),
        contentHash: EncryptionService.sha256Hex(body),
      );
      if (await file.exists()) await file.delete();
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Saved ${knowledge.entities.length} entities & '
            '${knowledge.relationships.length} links from "$filename" (file deleted).';
      });
      await _loadAll();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Failed saving manual KG entry: $e';
      });
    }
  }

  Future<void> _handleProcessFileToKg(File file) async {
    if (!widget.canProcess) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Wait until the LLM finishes loading first.'),
        ),
      );
      return;
    }
    if (_isProcessing) return;

    final name = p.basename(file.path);
    setState(() {
      _isProcessing = true;
      _activeProcessTab = 'files';
      _processingProgress = 0.0;
      _cancelKgProcessing = false;
      _statusMessage = 'Extracting "$name" into Knowledge Graph...';
    });
    BackgroundProcessController.instance.start(
      kind: BackgroundProcessKind.kgLlm,
      activeTab: 'files',
      statusMessage: 'Extracting "$name" into Knowledge Graph...',
      progress: 0.0,
    );

    try {
      final result = await widget.kgService.processSingleFileToKg(
        file,
        runLlm: widget.onRunExtraction,
        runInFileSession: widget.onRunInFileSession,
        isCancelled: () =>
            _cancelKgProcessing ||
            BackgroundProcessController.instance.cancelRequested,
        onStatus: (status) {
          BackgroundProcessController.instance.update(statusMessage: status);
          if (!mounted || _cancelKgProcessing) return;
          setState(() => _statusMessage = status);
        },
        onProgress: (current, total) {
          if (total <= 0) return;
          final p = current / total;
          BackgroundProcessController.instance.update(progress: p);
          if (!mounted || _cancelKgProcessing) return;
          setState(() => _processingProgress = p);
        },
      );
      final wasCancelled =
          _cancelKgProcessing ||
          BackgroundProcessController.instance.cancelRequested;
      final finalMsg = wasCancelled
          ? 'Stopped.'
          : result.isDuplicate
          ? '"$name" was a duplicate and has been deleted.'
          : 'Added +${result.entitiesAdded} entities, '
                '+${result.relationshipsAdded} links, '
                '+${result.factsAdded} facts from "$name" (file deleted).';
      BackgroundProcessController.instance.finish(finalMessage: finalMsg);
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _activeProcessTab = null;
        _processingProgress = null;
        _cancelKgProcessing = false;
        _statusMessage = finalMsg;
      });
    } catch (e) {
      final finalMsg = 'Failed processing "$name" to KG: $e';
      BackgroundProcessController.instance.finish(finalMessage: finalMsg);
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _activeProcessTab = null;
        _processingProgress = null;
        _cancelKgProcessing = false;
        _statusMessage = 'Failed processing "$name" to KG: $e';
        _statusMessage = finalMsg;
      });
    }
    await _loadAll();
  }

  Future<void> _handleProcessFileToEmbeddings(File file) async {
    if (_isProcessing) return;

    final name = p.basename(file.path);
    setState(() {
      _isProcessing = true;
      _statusMessage = 'Creating local embeddings for "$name"...';
    });

    try {
      final result = await widget.kgService.processSingleFileToEmbeddings(file);
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _statusMessage = result.isDuplicate
            ? '"$name" was already embedded and has been deleted.'
            : 'Stored +${result.chunksAdded} embedding chunk(s) from "$name" (file deleted).';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _statusMessage = 'Failed embedding "$name": $e';
      });
    }
    await _loadAll();
  }

  Future<void> _handleDeleteFile(File file) async {
    final name = p.basename(file.path);
    await _confirmDelete(
      title: 'Delete file?',
      content: 'Permanently delete "$name" from storage?',
      onConfirm: () async {
        if (await file.exists()) await file.delete();
        await widget.kgService.storageManager.appendLog(
          'User deleted file: $name',
        );
      },
    );
  }

  Future<void> _handleRetryFailed() async {
    final moved = await widget.kgService.storageManager.retryFailedFiles();
    if (!mounted) return;
    setState(() {
      _statusMessage = moved > 0
          ? 'Moved $moved failed file(s) back to pending.'
          : 'No failed files to retry.';
    });
    await _loadAll();
  }

  Future<void> _showAddFileOptions() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.upload_file),
              title: const Text('Import file from device'),
              subtitle: const Text(
                'Select a .txt or .md file (encrypted at rest)',
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _importDeviceFile();
              },
            ),
            ListTile(
              leading: const Icon(Icons.note_add_outlined),
              title: const Text('Write a new note'),
              subtitle: const Text('Save text as an encrypted .txt file'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _showWriteNoteDialog();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _importDeviceFile() async {
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['txt', 'md'],
      );
      if (picked.isEmpty) return;

      var imported = 0;
      var autoChunks = 0;
      for (final platformFile in picked) {
        final path = platformFile.path;
        if (path == null) continue;
        final content = await File(path).readAsString();
        if (content.trim().isEmpty) continue;
        final file = await widget.kgService.storageManager
            .writeEncryptedPendingFile(source: p.basename(path), body: content);
        imported++;
        if (_autoEmbedUploads) {
          final res = await widget.kgService.processSingleFileToEmbeddings(
            file,
          );
          autoChunks += res.chunksAdded;
        }
      }

      if (!mounted) return;
      setState(() {
        _statusMessage = imported > 0
            ? (_autoEmbedUploads
                  ? 'Imported $imported file(s) & auto-embedded +$autoChunks chunk(s).'
                  : 'Imported & encrypted $imported file(s). Tap a file to process it.')
            : 'Selected file was empty.';
      });
      await _loadAll();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Could not import file: $e';
      });
    }
  }

  Future<void> _showWriteNoteDialog() async {
    final sourceController = TextEditingController(text: 'Manual Input');
    final bodyController = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Write Memory File'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: sourceController,
                decoration: const InputDecoration(
                  labelText: 'Source',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: bodyController,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Information',
                  hintText: 'e.g. Rahul is working on Project Beta.\nThe deadline is 20 March 2027.',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (bodyController.text.trim().isEmpty) return;
              Navigator.of(context).pop(true);
            },
            child: const Text('Save Encrypted'),
          ),
        ],
      ),
    );

    if (saved == true && bodyController.text.trim().isNotEmpty) {
      await widget.kgService.storageManager.writeEncryptedPendingFile(
        source: sourceController.text,
        body: bodyController.text,
      );
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Saved encrypted .txt file. Tap it to process to KG or Embeddings.';
      });
      await _loadAll();
    }

    sourceController.dispose();
    bodyController.dispose();
  }

  Future<void> _showFileActions(File file) async {
    final filename = p.basename(file.path);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                filename,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.visibility_outlined),
              title: const Text('View decrypted content'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _viewDecryptedFile(file);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit file'),
              subtitle: const Text('Modify content and re-encrypt in place'),
              enabled: !_isProcessing,
              onTap: () {
                Navigator.of(sheetContext).pop();
                _showEditFileDialog(file);
              },
            ),
            ListTile(
              leading: const Icon(Icons.hub_outlined, color: Colors.indigo),
              title: const Text('Process to Knowledge Graph'),
              subtitle: const Text(
                'Choose LLM extraction or Manual entry, then delete file',
              ),
              enabled: !_isProcessing,
              onTap: () {
                Navigator.of(sheetContext).pop();
                _chooseKgProcessingMode(file);
              },
            ),
            ListTile(
              leading: const Icon(Icons.grain, color: Colors.teal),
              title: const Text('Store as Embeddings'),
              subtitle: const Text(
                'Chunk & store local offline vector embeddings, then delete file',
              ),
              enabled: !_isProcessing,
              onTap: () {
                Navigator.of(sheetContext).pop();
                _handleProcessFileToEmbeddings(file);
              },
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: Theme.of(context).colorScheme.error,
              ),
              title: const Text('Delete file'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _handleDeleteFile(file);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete({
    required String title,
    required String content,
    required Future<void> Function() onConfirm,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await onConfirm();
      await _loadAll();
    }
  }

  Future<void> _showEditFileDialog(File file) async {
    final filename = p.basename(file.path);
    try {
      final plaintext = await widget.kgService.storageManager.readDecryptedFile(
        file,
      );
      final parsed = MemoryStorageManager.parseDataFile(plaintext, filename);
      if (!mounted) return;

      final sourceCtrl = TextEditingController(text: parsed.source);
      final bodyCtrl = TextEditingController(text: parsed.body);

      final saved = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Edit $filename'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: sourceCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Source',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: bodyCtrl,
                  minLines: 4,
                  maxLines: 10,
                  decoration: const InputDecoration(
                    labelText: 'Content',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (bodyCtrl.text.trim().isEmpty) return;
                Navigator.of(context).pop(true);
              },
              child: const Text('Save Encrypted'),
            ),
          ],
        ),
      );

      if (saved == true && bodyCtrl.text.trim().isNotEmpty) {
        final updatedContent =
            'Event ID: ${parsed.eventId}\n'
            'Timestamp: ${parsed.timestamp}\n'
            'Source: ${sourceCtrl.text.trim().isEmpty ? 'Manual Input' : sourceCtrl.text.trim()}\n'
            '\n'
            '${bodyCtrl.text.trim()}\n';
        final encrypted = await widget
            .kgService
            .storageManager
            .encryptionService
            .encryptText(updatedContent);
        await file.writeAsString(encrypted, flush: true);
        if (!mounted) return;
        setState(() {
          _statusMessage = 'Saved changes to "$filename" (encrypted).';
        });
        await _loadAll();
      }

      sourceCtrl.dispose();
      bodyCtrl.dispose();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not edit file: $e')));
    }
  }

  Future<void> _viewDecryptedFile(File file) async {
    try {
      final plaintext = await widget.kgService.storageManager.readDecryptedFile(
        file,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(p.basename(file.path)),
          content: SingleChildScrollView(
            child: SelectableText(
              plaintext,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not decrypt file: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DefaultTabController(
      length: 6,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Knowledge & Files'),
          actions: [
            const SystemUsageGauge(),
            PopupMenuButton<String>(
              onSelected: (value) async {
                if (value == 'clear_all') {
                  await _confirmDelete(
                    title: 'Clear all memories?',
                    content: 'This removes all entities, relationships, facts, and embeddings from personal_memory.db.',
                    onConfirm: () => widget.kgService.database.clearAll(),
                  );
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'clear_all',
                  child: Text('Clear KG & Embeddings'),
                ),
              ],
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Graph'),
              Tab(text: 'Files'),
              Tab(text: 'Facts'),
              Tab(text: 'Embeddings'),
              Tab(text: 'Entities'),
              Tab(text: 'Apps'),
            ],
          ),
        ),
        body: Column(
          children: [
            if (_isProcessing || _statusMessage != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                color: colorScheme.surfaceContainerLow,
                child: Row(
                  children: [
                    if (_isProcessing)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: _processingProgress != null
                            ? SizedBox(
                                width: 38,
                                height: 38,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    CircularProgressIndicator(
                                      value: _processingProgress!.clamp(
                                        0.0,
                                        1.0,
                                      ),
                                      strokeWidth: 3.5,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        _progressColor(_processingProgress!),
                                      ),
                                      backgroundColor:
                                          colorScheme.surfaceContainerHighest,
                                    ),
                                    Text(
                                      '${(_processingProgress! * 100).round()}%',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                  ],
                                ),
                              )
                            : const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                      ),
                    Expanded(
                      child: Text(
                        _statusMessage ?? 'Working...',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    if (_isProcessing) ...[
                      const SizedBox(width: 8),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: colorScheme.error,
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: _requestCancel,
                        icon: const Icon(Icons.cancel_outlined, size: 16),
                        label: const Text('Cancel'),
                      ),
                    ],
                  ],
                ),
              ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        _buildGraphTab(),
                        _buildFilesTab(),
                        _buildFactsTab(),
                        _buildEmbeddingsTab(),
                        _buildEntitiesTab(),
                        _buildAppsTab(),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditEntityDialog(MemoryEntity entity) async {
    if (entity.id == null) return;
    final nameController = TextEditingController(text: entity.name);
    const knownTypes = [
      'person',
      'project',
      'organization',
      'location',
      'date',
      'role',
      'technology',
      'concept',
    ];
    var selectedType = knownTypes.contains(entity.entityType.toLowerCase())
        ? entity.entityType.toLowerCase()
        : 'concept';

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Edit Node'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Node Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: selectedType,
                decoration: const InputDecoration(
                  labelText: 'Entity Type',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final t in knownTypes)
                    DropdownMenuItem(value: t, child: Text(t)),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setDialogState(() => selectedType = value);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (nameController.text.trim().isEmpty) return;
                Navigator.of(context).pop(true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && nameController.text.trim().isNotEmpty) {
      try {
        await widget.kgService.database.updateEntity(
          id: entity.id!,
          name: nameController.text,
          entityType: selectedType,
        );
        if (!mounted) return;
        setState(() {
          _statusMessage = 'Updated node "${nameController.text.trim()}".';
        });
        await _loadAll();
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _statusMessage = 'Could not update node: $e';
        });
      }
    }
    nameController.dispose();
  }

  Future<void> _showAddLinkedNodeDialog(MemoryEntity sourceEntity) async {
    if (sourceEntity.id == null) return;
    final predicateController = TextEditingController();
    final targetNameController = TextEditingController();
    const knownTypes = [
      'person',
      'project',
      'organization',
      'location',
      'date',
      'role',
      'technology',
      'concept',
    ];
    var targetType = 'concept';
    var reverseDirection = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Add Node Linked to "${sourceEntity.name}"'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: predicateController,
                  decoration: const InputDecoration(
                    labelText: 'Relationship label',
                    hintText: 'e.g. works on, located in, manages',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: targetNameController,
                  decoration: const InputDecoration(
                    labelText: 'New or existing node name',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: targetType,
                  decoration: const InputDecoration(
                    labelText: 'Node Entity Type',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final t in knownTypes)
                      DropdownMenuItem(value: t, child: Text(t)),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => targetType = value);
                    }
                  },
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: reverseDirection,
                  onChanged: (v) => setDialogState(() => reverseDirection = v),
                  title: const Text('Reverse arrow direction'),
                  subtitle: Text(
                    reverseDirection
                        ? 'New node → ${sourceEntity.name}'
                        : '${sourceEntity.name} → New node',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (predicateController.text.trim().isEmpty ||
                    targetNameController.text.trim().isEmpty) {
                  return;
                }
                Navigator.of(context).pop(true);
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      try {
        await widget.kgService.database.addNodeWithRelationship(
          sourceEntityId: sourceEntity.id!,
          predicate: predicateController.text,
          targetName: targetNameController.text,
          targetType: targetType,
          reverseDirection: reverseDirection,
        );
        if (!mounted) return;
        setState(() {
          _statusMessage =
              'Added link "${predicateController.text.trim()}" to "${targetNameController.text.trim()}".';
        });
        await _loadAll();
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _statusMessage = 'Could not add linked node: $e';
        });
      }
    }
    predicateController.dispose();
    targetNameController.dispose();
  }

  Future<void> _showEditRelationshipDialog(MemoryRelationship rel) async {
    if (rel.id == null) return;
    final predicateController = TextEditingController(text: rel.predicate);
    var swapDirection = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Edit Relationship'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: predicateController,
                decoration: const InputDecoration(
                  labelText: 'Relationship label',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: swapDirection,
                onChanged: (v) => setDialogState(() => swapDirection = v),
                title: const Text('Swap direction'),
                subtitle: Text(
                  swapDirection
                      ? '${rel.objectName} → ${rel.subjectName}'
                      : '${rel.subjectName} → ${rel.objectName}',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (predicateController.text.trim().isEmpty) return;
                Navigator.of(context).pop(true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && predicateController.text.trim().isNotEmpty) {
      try {
        await widget.kgService.database.updateRelationship(
          id: rel.id!,
          predicate: predicateController.text,
          swapDirection: swapDirection,
        );
        if (!mounted) return;
        setState(() {
          _statusMessage = 'Updated relationship.';
        });
        await _loadAll();
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _statusMessage = 'Could not update relationship: $e';
        });
      }
    }
    predicateController.dispose();
  }

  Widget _buildGraphTab() {
    return Neo4jGraphView(
      entities: _entities,
      relationships: _relationships,
      facts: _facts,
      onAddLinkedNode: _showAddLinkedNodeDialog,
      onEditEntity: _showEditEntityDialog,
      onDeleteEntity: (entity) => _confirmDelete(
        title: 'Delete node "${entity.name}"?',
        content: 'Linked relationships and facts for this node will also be removed.',
        onConfirm: () => widget.kgService.database.deleteEntity(entity.id!),
      ),
      onEditRelationship: _showEditRelationshipDialog,
      onDeleteRelationship: (rel) => _confirmDelete(
        title: 'Delete relationship?',
        content: '${rel.subjectName} — ${rel.predicate} → ${rel.objectName}',
        onConfirm: () => widget.kgService.database.deleteRelationship(rel.id!),
      ),
    );
  }

  String _sourceLabelForFilename(String filename) {
    final idx = filename.indexOf('_20');
    if (idx > 0) {
      return filename.substring(0, idx).replaceAll('_', ' ');
    }
    final firstUnderscore = filename.indexOf('_');
    if (firstUnderscore > 0 &&
        !RegExp(r'^\d+$').hasMatch(filename.substring(0, firstUnderscore))) {
      return filename.substring(0, firstUnderscore);
    }
    return 'Manual';
  }

  Future<void> _handleBatchDeleteFiles(List<File> files) async {
    if (files.isEmpty) return;
    await _confirmDelete(
      title: 'Delete ${files.length} file(s)?',
      content: 'Permanently delete the selected files from storage?',
      onConfirm: () async {
        for (final file in files) {
          if (await file.exists()) await file.delete();
        }
        await widget.kgService.storageManager.appendLog(
          'Batch deleted ${files.length} file(s).',
        );
        _selectedFilePaths.clear();
        _isFileSelectionMode = false;
      },
    );
  }

  Future<void> _handleBatchFilesToKg(List<File> files) async {
    if (_isProcessing || files.isEmpty) return;

    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Process ${files.length} File(s) to KG'),
        content: const Text(
          'How do you want to extract entities and relationships from the selected files?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).pop('manual'),
            icon: const Icon(Icons.edit_note),
            label: const Text('Manual'),
          ),
          FilledButton.icon(
            onPressed: widget.canProcess
                ? () => Navigator.of(context).pop('llm')
                : null,
            icon: const Icon(Icons.auto_awesome),
            label: const Text('Use LLM'),
          ),
        ],
      ),
    );

    if (choice == 'manual') {
      setState(() {
        _isProcessing = true;
        _activeProcessTab = 'files';
      });
      try {
        for (final file in files) {
          if (!mounted) break;
          await _handleManualProcessFileToKg(file);
        }
      } finally {
        if (mounted) {
          setState(() {
            _isProcessing = false;
            _activeProcessTab = null;
            _selectedFilePaths.clear();
            _isFileSelectionMode = false;
          });
        }
      }
      return;
    }

    if (choice != 'llm') return;
    if (!widget.canProcess) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Wait until the LLM finishes loading first.'),
        ),
      );
      return;
    }

    setState(() {
      _isProcessing = true;
      _activeProcessTab = 'files';
      _processingProgress = 0.0;
      _cancelKgProcessing = false;
      _statusMessage = 'Processing ${files.length} selected file(s) to KG...';
    });
    BackgroundProcessController.instance.start(
      kind: BackgroundProcessKind.kgLlm,
      activeTab: 'files',
      statusMessage: 'Processing ${files.length} selected file(s) to KG...',
      progress: 0.0,
    );

    var processed = 0;
    var failed = 0;
    var entities = 0;
    var rels = 0;
    var facts = 0;
    for (var i = 0; i < files.length; i++) {
      final file = files[i];
      if (_cancelKgProcessing) break;
      try {
        final res = await widget.kgService.processSingleFileToKg(
          file,
          runLlm: widget.onRunExtraction,
          runInFileSession: widget.onRunInFileSession,
          isCancelled: () => _cancelKgProcessing,
          onStatus: (s) {
            if (!mounted || _cancelKgProcessing) return;
            setState(() => _statusMessage = s);
          },
        );
        if (_cancelKgProcessing) break;
        entities += res.entitiesAdded;
        rels += res.relationshipsAdded;
        facts += res.factsAdded;
        processed++;
      } catch (_) {
        failed++;
      } finally {
        if (mounted) {
          setState(() => _processingProgress = (i + 1) / files.length);
        }
      }
    }

    if (!mounted) return;
    final wasCancelled = _cancelKgProcessing;
    setState(() {
      _isProcessing = false;
      _activeProcessTab = null;
      _processingProgress = null;
      _cancelKgProcessing = false;
      _selectedFilePaths.clear();
      _isFileSelectionMode = false;
      _statusMessage = wasCancelled
          ? 'Stopped after $processed/${files.length} file(s).'
          : 'Processed $processed/${files.length} file(s) to KG '
                '(+$entities entities, +$rels links, +$facts facts'
                '${failed > 0 ? ', $failed failed' : ''}).';
    });
    BackgroundProcessController.instance.finish(finalMessage: _statusMessage);
    await _loadAll();
  }

  Future<void> _handleBatchFilesToEmbeddings(List<File> files) async {
    if (_isProcessing || files.isEmpty) return;

    setState(() {
      _isProcessing = true;
      _cancelKgProcessing = false;
      _statusMessage = 'Embedding ${files.length} selected file(s)...';
    });

    var processed = 0;
    var failed = 0;
    var totalChunks = 0;
    for (final file in files) {
      if (_cancelKgProcessing) break;
      try {
        final res = await widget.kgService.processSingleFileToEmbeddings(file);
        if (_cancelKgProcessing) break;
        totalChunks += res.chunksAdded;
        processed++;
      } catch (_) {
        failed++;
      }
    }

    if (!mounted) return;
    final wasCancelled = _cancelKgProcessing;
    setState(() {
      _isProcessing = false;
      _cancelKgProcessing = false;
      _selectedFilePaths.clear();
      _isFileSelectionMode = false;
      _statusMessage = wasCancelled
          ? 'Stopped after $processed/${files.length} file(s).'
          : 'Embedded $processed/${files.length} file(s) '
                '(+$totalChunks chunk(s)'
                '${failed > 0 ? ', $failed failed' : ''}).';
    });
    await _loadAll();
  }

  Widget _buildFilesTab() {
    final sourceByFilename = <String, MemorySource>{
      for (final s in _sources) s.filename: s,
    };

    final allFiles = [..._pendingFiles, ..._failedFiles];
    final availableSources =
        allFiles
            .map((f) => _sourceLabelForFilename(p.basename(f.path)))
            .toSet()
            .toList()
          ..sort();

    List<File> applyFilter(List<File> files) {
      if (_fileSourceFilters.isEmpty) return files;
      return files
          .where(
            (f) => _fileSourceFilters.contains(
              _sourceLabelForFilename(p.basename(f.path)),
            ),
          )
          .toList();
    }

    final visiblePending = applyFilter(_pendingFiles);
    final visibleFailed = applyFilter(_failedFiles);
    final visibleAll = [...visiblePending, ...visibleFailed];
    final selectedFiles = allFiles
        .where((f) => _selectedFilePaths.contains(f.path))
        .toList();
    final allVisibleSelected =
        visibleAll.isNotEmpty &&
        visibleAll.every((f) => _selectedFilePaths.contains(f.path));

    Widget section(String title, List<File> files, Color badgeColor) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              '$title (${files.length})',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          if (files.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('None', style: TextStyle(color: Colors.grey)),
            )
          else
            for (final file in files)
              Builder(
                builder: (context) {
                  final filename = p.basename(file.path);
                  final sourceLabel = _sourceLabelForFilename(filename);
                  final sourceColor = Neo4jGraphView.colorForType(sourceLabel);
                  final isSelected = _selectedFilePaths.contains(file.path);
                  return Card(
                    child: ListTile(
                      leading: _isFileSelectionMode
                          ? Checkbox(
                              value: isSelected,
                              onChanged: _isProcessing
                                  ? null
                                  : (checked) {
                                      setState(() {
                                        if (checked == true) {
                                          _selectedFilePaths.add(file.path);
                                        } else {
                                          _selectedFilePaths.remove(file.path);
                                        }
                                      });
                                    },
                            )
                          : CircleAvatar(
                              radius: 16,
                              backgroundColor: sourceColor.withValues(
                                alpha: 0.16,
                              ),
                              child: Icon(
                                Icons.lock_outline,
                                size: 16,
                                color: badgeColor,
                              ),
                            ),
                      title: Text(filename),
                      subtitle: Text(
                        sourceByFilename[filename]?.errorMessage ??
                            'Source: $sourceLabel',
                      ),
                      trailing: _isFileSelectionMode
                          ? null
                          : const Icon(Icons.chevron_right),
                      onLongPress: _isProcessing
                          ? null
                          : () {
                              setState(() {
                                _isFileSelectionMode = true;
                                _selectedFilePaths.add(file.path);
                              });
                            },
                      onTap: () {
                        if (_isFileSelectionMode) {
                          if (_isProcessing) return;
                          setState(() {
                            if (isSelected) {
                              _selectedFilePaths.remove(file.path);
                            } else {
                              _selectedFilePaths.add(file.path);
                            }
                          });
                        } else {
                          _showFileActions(file);
                        }
                      },
                    ),
                  );
                },
              ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: SwitchListTile(
            value: _autoEmbedUploads,
            onChanged: _setAutoEmbedUploads,
            title: const Text('Auto-process uploads to chunks'),
            subtitle: const Text(
              'When ON, uploaded files & synced notifications automatically '
              'chunk into embeddings.',
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (availableSources.isNotEmpty) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                if (_fileSourceFilters.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(Icons.filter_alt_off, size: 14),
                      label: const Text('Clear filter'),
                      onPressed: () =>
                          setState(() => _fileSourceFilters.clear()),
                    ),
                  ),
                for (final src in availableSources)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      visualDensity: VisualDensity.compact,
                      selected: _fileSourceFilters.contains(src),
                      showCheckmark: true,
                      avatar: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: Neo4jGraphView.colorForType(src),
                          shape: BoxShape.circle,
                        ),
                      ),
                      label: Text(
                        src,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            _fileSourceFilters.add(src);
                          } else {
                            _fileSourceFilters.remove(src);
                          }
                        });
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (_isFileSelectionMode)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton.icon(
                onPressed: _isProcessing
                    ? null
                    : () {
                        setState(() {
                          if (allVisibleSelected) {
                            _selectedFilePaths.clear();
                          } else {
                            for (final f in visibleAll) {
                              _selectedFilePaths.add(f.path);
                            }
                          }
                        });
                      },
                icon: Icon(
                  allVisibleSelected ? Icons.deselect : Icons.select_all,
                  size: 18,
                ),
                label: Text(allVisibleSelected ? 'Deselect All' : 'Select All'),
              ),
              FilledButton.tonalIcon(
                onPressed: (selectedFiles.isNotEmpty && !_isProcessing)
                    ? () => _handleBatchFilesToKg(selectedFiles)
                    : null,
                icon: const Icon(Icons.hub_outlined, size: 16),
                label: Text('To KG (${selectedFiles.length})'),
              ),
              FilledButton.tonalIcon(
                onPressed: (selectedFiles.isNotEmpty && !_isProcessing)
                    ? () => _handleBatchFilesToEmbeddings(selectedFiles)
                    : null,
                icon: const Icon(Icons.grain, size: 16),
                label: Text('Embed (${selectedFiles.length})'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
                onPressed: (selectedFiles.isNotEmpty && !_isProcessing)
                    ? () => _handleBatchDeleteFiles(selectedFiles)
                    : null,
                icon: const Icon(Icons.delete_outline, size: 16),
                label: const Text('Delete'),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    _selectedFilePaths.clear();
                    _isFileSelectionMode = false;
                  });
                },
                child: const Text('Done'),
              ),
            ],
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _showAddFileOptions,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add File'),
              ),
              if (_isProcessing)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                  ),
                  onPressed: _requestCancel,
                  icon: const Icon(Icons.cancel_outlined, size: 18),
                  label: const Text('Cancel'),
                ),
              if (_failedFiles.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: _isProcessing ? null : _handleRetryFailed,
                  icon: const Icon(Icons.replay, size: 16),
                  label: const Text('Retry Failed'),
                ),
            ],
          ),
        const SizedBox(height: 12),
        section('Pending', visiblePending, Colors.orange),
        section('Failed', visibleFailed, Colors.red),
      ],
    );
  }

  Widget _buildFactsTab() {
    if (_facts.isEmpty) {
      return const Center(child: Text('No facts stored yet.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _facts.length,
      itemBuilder: (context, index) {
        final fact = _facts[index];
        return Card(
          child: ListTile(
            title: Text(fact.statement),
            subtitle: Text(
              '${fact.entityName} • ${fact.attribute}: ${fact.value}\n'
              'Source: ${fact.sourceName} (${fact.sourceEventId}) • ${fact.timestamp}',
            ),
            isThreeLine: true,
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Delete fact',
              onPressed: fact.id == null
                  ? null
                  : () => _confirmDelete(
                      title: 'Delete fact?',
                      content: fact.statement,
                      onConfirm: () =>
                          widget.kgService.database.deleteFact(fact.id!),
                    ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showEditEmbeddingDialog(MemoryEmbedding emb) async {
    if (emb.id == null || _isProcessing) return;
    final controller = TextEditingController(text: emb.content);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Edit Chunk #${emb.chunkIndex + 1}'),
        content: TextField(
          controller: controller,
          minLines: 4,
          maxLines: 8,
          decoration: const InputDecoration(
            labelText: 'Chunk Content',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().isEmpty) return;
              Navigator.of(context).pop(true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true && controller.text.trim().isNotEmpty) {
      final newContent = controller.text.trim();
      final vector = LocalEmbedder.embed(newContent);
      final newHash = EncryptionService.sha256Hex(
        '${emb.sourceEventId}|${emb.chunkIndex}|$newContent',
      );
      await widget.kgService.database.updateEmbedding(
        id: emb.id!,
        content: newContent,
        vectorJson: LocalEmbedder.encodeVector(vector),
        contentHash: newHash,
      );
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Updated embedding chunk #${emb.chunkIndex + 1}.';
      });
      await _loadAll();
    }
    controller.dispose();
  }

  static Color _progressColor(double progress) {
    final p = progress.clamp(0.0, 1.0);
    if (p < 0.33) {
      return Color.lerp(Colors.red, Colors.orange, p / 0.33)!;
    } else if (p < 0.66) {
      return Color.lerp(Colors.orange, Colors.amber, (p - 0.33) / 0.33)!;
    }
    return Color.lerp(Colors.amber, Colors.green, (p - 0.66) / 0.34)!;
  }

  Future<void> _handleSelectedEmbeddingsToKg() async {
    final selectedChunks = _embeddings
        .where((e) => e.id != null && _selectedEmbeddingIds.contains(e.id))
        .toList();
    if (selectedChunks.isEmpty) return;

    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Add ${selectedChunks.length} Chunk(s) to KG'),
        content: const Text(
          'How do you want to extract entities and relationships from the selected chunks?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).pop('manual'),
            icon: const Icon(Icons.edit_note),
            label: const Text('Manual'),
          ),
          FilledButton.icon(
            onPressed: widget.canProcess
                ? () => Navigator.of(context).pop('llm')
                : null,
            icon: const Icon(Icons.auto_awesome),
            label: const Text('Use LLM'),
          ),
        ],
      ),
    );

    if (choice == 'llm') {
      await _processChunksToKg(selectedChunks);
    } else if (choice == 'manual') {
      await _handleManualChunksToKg(selectedChunks);
    }
  }

  Future<void> _handleManualChunksToKg(List<MemoryEmbedding> chunks) async {
    if (chunks.isEmpty) return;
    final first = chunks.first;
    final filename = first.filename;
    final timestamp = first.timestamp;
    final content = chunks.map((c) => c.content).join('\n\n');

    final knowledge = await _showManualKgReviewDialog(
      title: 'Manual KG ($filename)',
      subtitle:
          '${chunks.length} chunk(s) • $timestamp • Edit, remove, or add items',
      text: content,
    );
    if (knowledge == null) return;

    final sourceFile = ParsedDataFile(
      eventId: first.sourceEventId,
      timestamp: timestamp,
      source: first.sourceName,
      body: content,
      filename: filename,
    );
    await widget.kgService.database.saveExtractedKnowledge(
      knowledge: knowledge,
      sourceFile: sourceFile,
      contentHash: first.contentHash,
    );
    for (final c in chunks) {
      if (c.id != null) await widget.kgService.database.deleteEmbedding(c.id!);
    }
    if (mounted) {
      setState(() {
        _selectedEmbeddingIds.clear();
        _isEmbeddingSelectionMode = false;
        _statusMessage =
            'Saved ${knowledge.entities.length} entities & '
            '${knowledge.relationships.length} links from "$filename" (${chunks.length} chunk(s)).';
      });
      await _loadAll();
    }
  }

  Future<void> _processChunksToKg(List<MemoryEmbedding> chunksToProcess) async {
    if (!widget.canProcess) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Wait until the LLM finishes loading first.'),
        ),
      );
      return;
    }
    if (_isProcessing || chunksToProcess.isEmpty) return;

    setState(() {
      _isProcessing = true;
      _activeProcessTab = 'embeddings';
      _processingProgress = 0.0;
      _cancelKgProcessing = false;
      _statusMessage =
          'Extracting ${chunksToProcess.length} chunk(s) to KG (same LLM thread per file)...';
    });
    BackgroundProcessController.instance.start(
      kind: BackgroundProcessKind.kgLlm,
      activeTab: 'embeddings',
      statusMessage:
          'Extracting ${chunksToProcess.length} chunk(s) to KG (same LLM thread per file)...',
      progress: 0.0,
    );

    final result = await widget.kgService.processEmbeddingChunksToKg(
      chunksToProcess,
      runLlm: widget.onRunExtraction,
      runInFileSession: widget.onRunInFileSession,
      isCancelled: () => _cancelKgProcessing,
      onStatus: (status) {
        if (!mounted) return;
        setState(() => _statusMessage = status);
      },
      onProgress: (current, total) {
        if (total <= 0) return;
        final p = current / total;
        BackgroundProcessController.instance.update(progress: p);
        if (!mounted) return;
        setState(() => _processingProgress = p);
      },
    );

    if (!mounted) return;
    setState(() {
      _isProcessing = false;
      _activeProcessTab = null;
      _processingProgress = null;
      _cancelKgProcessing = false;
      _selectedEmbeddingIds.clear();
      _isEmbeddingSelectionMode = false;
      final prefix = result.cancelled ? 'Cancelled after' : 'Processed';
      _statusMessage =
          '$prefix ${result.processedChunks}/${chunksToProcess.length} chunk(s): '
          '+${result.entitiesAdded} entities, '
          '+${result.relationshipsAdded} links, '
          '+${result.factsAdded} facts'
          '${result.errors.isNotEmpty ? ' (${result.errors.length} failed)' : ''}.';
    });
    BackgroundProcessController.instance.finish(finalMessage: _statusMessage);
    await _loadAll();
  }

  Widget _buildEmbeddingsTab() {
    if (_embeddings.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No embedded files yet.\nTap a file in the Files tab and choose "Store as Embeddings".',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final allSelected =
        _embeddings.isNotEmpty &&
        _embeddings.every(
          (e) => e.id != null && _selectedEmbeddingIds.contains(e.id),
        );

    return Column(
      children: [
        Card(
          margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: SwitchListTile(
            dense: true,
            value: _autoChunkToKg,
            onChanged: _isProcessing ? null : _setAutoChunkToKg,
            title: const Text('Automatically chunk to KG'),
            subtitle: const Text(
              'Keeps one LLM thread per file & deletes chunks after KG save.',
            ),
          ),
        ),
        if (_isEmbeddingSelectionMode || _isProcessing)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: Row(
              children: [
                if (_isEmbeddingSelectionMode)
                  TextButton.icon(
                    onPressed: _isProcessing
                        ? null
                        : () {
                            setState(() {
                              if (allSelected) {
                                _selectedEmbeddingIds.clear();
                              } else {
                                for (final e in _embeddings) {
                                  if (e.id != null) {
                                    _selectedEmbeddingIds.add(e.id!);
                                  }
                                }
                              }
                            });
                          },
                    icon: Icon(
                      allSelected ? Icons.deselect : Icons.select_all,
                      size: 18,
                    ),
                    label: Text(allSelected ? 'Deselect All' : 'Select All'),
                  ),
                const Spacer(),
                if (_isProcessing && _activeProcessTab == 'embeddings')
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.error,
                      foregroundColor: Theme.of(context).colorScheme.onError,
                    ),
                    onPressed: _requestCancel,
                    icon: const Icon(Icons.cancel_outlined, size: 16),
                    label: const Text('Cancel'),
                  )
                else ...[
                  FilledButton.icon(
                    onPressed:
                        (!_isProcessing &&
                            _selectedEmbeddingIds.isNotEmpty &&
                            widget.canProcess)
                        ? _handleSelectedEmbeddingsToKg
                        : null,
                    icon: const Icon(Icons.hub_outlined, size: 16),
                    label: Text('Add to KG (${_selectedEmbeddingIds.length})'),
                  ),
                  const SizedBox(width: 6),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _selectedEmbeddingIds.clear();
                        _isEmbeddingSelectionMode = false;
                      });
                    },
                    child: const Text('Done'),
                  ),
                ],
              ],
            ),
          ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            itemCount: _embeddings.length,
            itemBuilder: (context, index) {
              final emb = _embeddings[index];
              final isSelected =
                  emb.id != null && _selectedEmbeddingIds.contains(emb.id);
              return Card(
                child: ListTile(
                  leading: _isEmbeddingSelectionMode
                      ? Checkbox(
                          value: isSelected,
                          onChanged: (_isProcessing || emb.id == null)
                              ? null
                              : (checked) {
                                  setState(() {
                                    if (checked == true) {
                                      _selectedEmbeddingIds.add(emb.id!);
                                    } else {
                                      _selectedEmbeddingIds.remove(emb.id!);
                                    }
                                  });
                                },
                        )
                      : null,
                  onLongPress: (_isProcessing || emb.id == null)
                      ? null
                      : () {
                          setState(() {
                            _isEmbeddingSelectionMode = true;
                            _selectedEmbeddingIds.add(emb.id!);
                          });
                        },
                  onTap:
                      _isEmbeddingSelectionMode &&
                          !_isProcessing &&
                          emb.id != null
                      ? () {
                          setState(() {
                            if (isSelected) {
                              _selectedEmbeddingIds.remove(emb.id!);
                            } else {
                              _selectedEmbeddingIds.add(emb.id!);
                            }
                          });
                        }
                      : null,
                  title: Text(
                    emb.content,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    'Chunk #${emb.chunkIndex + 1} • ${emb.timestamp}',
                  ),
                  trailing: _isEmbeddingSelectionMode
                      ? null
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              tooltip: 'Edit chunk',
                              onPressed: (_isProcessing || emb.id == null)
                                  ? null
                                  : () => _showEditEmbeddingDialog(emb),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 20),
                              tooltip: 'Delete embedding chunk',
                              onPressed: (_isProcessing || emb.id == null)
                                  ? null
                                  : () => _confirmDelete(
                                      title: 'Delete embedding chunk?',
                                      content: emb.content,
                                      onConfirm: () => widget.kgService.database
                                          .deleteEmbedding(emb.id!),
                                    ),
                            ),
                          ],
                        ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _addExcludedWord() async {
    final word = _excludedWordController.text.trim();
    if (word.isEmpty) return;
    if (_excludedWords.any((w) => w.toLowerCase() == word.toLowerCase())) {
      _excludedWordController.clear();
      return;
    }
    final next = [..._excludedWords, word];
    _excludedWordController.clear();
    setState(() => _excludedWords = next);
    await widget.notificationService?.setExcludedWords(next);
  }

  Future<void> _removeExcludedWord(String word) async {
    final next = _excludedWords.where((w) => w != word).toList();
    setState(() => _excludedWords = next);
    await widget.notificationService?.setExcludedWords(next);
  }

  Future<void> _editExcludedWord(int index) async {
    final controller = TextEditingController(text: _excludedWords[index]);
    final updated = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Excluded Word'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Word or phrase to exclude',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (v) => Navigator.of(context).pop(v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (updated == null || updated.isEmpty) return;
    final next = List<String>.from(_excludedWords);
    next[index] = updated;
    setState(() => _excludedWords = next);
    await widget.notificationService?.setExcludedWords(next);
  }

  Future<void> _removeExclusionRule(String ruleId) async {
    final next = _exclusionRules.where((r) => r.id != ruleId).toList();
    setState(() => _exclusionRules = next);
    await widget.notificationService?.setExclusionRules(next);
  }

  String _formatRuleApps(List<String> appIds) {
    if (appIds.isEmpty) return 'All Apps';
    final labels = appIds.map((id) {
      for (final app in _allApps) {
        if (app.id == id) return app.label;
      }
      return id;
    }).toList();
    return labels.join(', ');
  }

  Future<void> _showExclusionRuleDialog({ExclusionRule? existing}) async {
    final controllers = <TextEditingController>[
      if (existing != null && existing.terms.isNotEmpty)
        for (final t in existing.terms) TextEditingController(text: t.word)
      else
        TextEditingController(),
    ];
    final operators = <FilterOperator>[
      if (existing != null && existing.terms.isNotEmpty)
        for (final t in existing.terms) t.operator
      else
        FilterOperator.or,
    ];
    final selectedApps = Set<String>.from(existing?.appIds ?? const []);

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(
            existing == null ? 'Add AND / OR Filter Rule' : 'Edit Filter Rule',
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < controllers.length; i++) ...[
                    if (i > 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            ChoiceChip(
                              visualDensity: VisualDensity.compact,
                              label: const Text('AND'),
                              selected: operators[i] == FilterOperator.and,
                              onSelected: (_) => setDialogState(
                                () => operators[i] = FilterOperator.and,
                              ),
                            ),
                            const SizedBox(width: 6),
                            ChoiceChip(
                              visualDensity: VisualDensity.compact,
                              label: const Text('OR'),
                              selected: operators[i] == FilterOperator.or,
                              onSelected: (_) => setDialogState(
                                () => operators[i] = FilterOperator.or,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              iconSize: 18,
                              tooltip: 'Remove word',
                              onPressed: () {
                                setDialogState(() {
                                  controllers[i].dispose();
                                  controllers.removeAt(i);
                                  operators.removeAt(i);
                                });
                              },
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                      ),
                    TextField(
                      controller: controllers[i],
                      decoration: InputDecoration(
                        labelText: i == 0
                            ? 'Word / phrase'
                            : 'Next word / phrase',
                        hintText: i == 0 ? 'e.g. EMI' : 'e.g. payment',
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () {
                      setDialogState(() {
                        controllers.add(TextEditingController());
                        operators.add(FilterOperator.or);
                      });
                    },
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add AND / OR word'),
                  ),
                  const Divider(height: 16),
                  Text(
                    'Apply to Apps',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    selectedApps.isEmpty
                        ? 'Currently: All Apps'
                        : 'Selected: ${selectedApps.length} app(s)',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      FilterChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('All Apps'),
                        selected: selectedApps.isEmpty,
                        onSelected: (_) => setDialogState(selectedApps.clear),
                      ),
                      for (final app in kMonitoredApps)
                        FilterChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(app.label),
                          selected: selectedApps.contains(app.id),
                          onSelected: (checked) {
                            setDialogState(() {
                              if (checked) {
                                selectedApps.add(app.id);
                              } else {
                                selectedApps.remove(app.id);
                              }
                            });
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final hasWord = controllers.any(
                  (c) => c.text.trim().isNotEmpty,
                );
                if (!hasWord) return;
                Navigator.of(context).pop(true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      final terms = <ExclusionTerm>[];
      for (var i = 0; i < controllers.length; i++) {
        final w = controllers[i].text.trim();
        if (w.isEmpty) continue;
        terms.add(
          ExclusionTerm(
            word: w,
            operator: terms.isEmpty ? FilterOperator.or : operators[i],
          ),
        );
      }
      if (terms.isNotEmpty) {
        final rule = ExclusionRule(
          id: existing?.id ?? 'rule_${DateTime.now().microsecondsSinceEpoch}',
          terms: terms,
          appIds: selectedApps.toList(),
        );
        final next = existing == null
            ? [..._exclusionRules, rule]
            : _exclusionRules
                  .map((r) => r.id == existing.id ? rule : r)
                  .toList();
        setState(() => _exclusionRules = next);
        await widget.notificationService?.setExclusionRules(next);
      }
    }

    for (final c in controllers) {
      c.dispose();
    }
  }

  Widget _buildAppsTab() {
    final allSelected =
        _allApps.isNotEmpty &&
        _allApps.every((a) => _enabledAppIds.contains(a.id));

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        if (widget.notificationService != null &&
            widget.notificationService!.isSupported) ...[
          Card(
            child: ListTile(
              leading: Icon(
                _notifPermissionGranted
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
                color: _notifPermissionGranted ? Colors.green : Colors.orange,
              ),
              title: const Text('Notification Capture'),
              subtitle: Text(
                _notifPermissionGranted
                    ? (_autoSyncNotifications
                          ? 'Auto-sync ON ($_lastKnownFileCount files)'
                          : 'Active — manual sync only')
                    : 'Grant access to capture notifications',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Switch(
                    value: _autoSyncNotifications,
                    activeTrackColor: Colors.green,
                    activeThumbColor: Colors.white,
                    onChanged: _setAutoSyncNotifications,
                  ),
                  const SizedBox(width: 4),
                  FilledButton.tonal(
                    onPressed: _syncNotifications,
                    child: Text(_notifPermissionGranted ? 'Sync' : 'Allow'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Card(
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            initiallyExpanded: false,
            tilePadding: const EdgeInsets.symmetric(horizontal: 12),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            title: Text(
              'Exclude Words / Phrases',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            subtitle: Text(
              '${_excludedWords.length} word(s) • ${_exclusionRules.length} rule(s)',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Notifications containing these words are skipped. Tap a chip to edit, or × to remove.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _excludedWordController,
                          decoration: InputDecoration(
                            hintText: 'Add word or phrase to exclude...',
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                          ),
                          onSubmitted: (_) => _addExcludedWord(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonalIcon(
                        onPressed: _addExcludedWord,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add'),
                      ),
                    ],
                  ),
                  if (_excludedWords.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var i = 0; i < _excludedWords.length; i++)
                          InputChip(
                            label: Text(_excludedWords[i]),
                            onPressed: () => _editExcludedWord(i),
                            onDeleted: () =>
                                _removeExcludedWord(_excludedWords[i]),
                            deleteIcon: const Icon(Icons.close, size: 16),
                          ),
                      ],
                    ),
                  ],
                  const Divider(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'AND / OR Rules (${_exclusionRules.length})',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () => _showExclusionRuleDialog(),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add Rule'),
                      ),
                    ],
                  ),
                  if (_exclusionRules.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final rule in _exclusionRules)
                          InputChip(
                            label: Text(
                              '${rule.toDisplayExpression()} • ${_formatRuleApps(rule.appIds)}',
                            ),
                            onPressed: () =>
                                _showExclusionRuleDialog(existing: rule),
                            onDeleted: () => _removeExclusionRule(rule.id),
                            deleteIcon: const Icon(Icons.close, size: 16),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                'All Apps (${_enabledAppIds.length}/${_allApps.length})',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () => _toggleAllApps(!allSelected),
              icon: Icon(
                allSelected ? Icons.deselect : Icons.select_all,
                size: 18,
              ),
              label: Text(allSelected ? 'Deselect All' : 'Select All'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Personal messages, replies, mentions (@), and payment send/receive alerts are captured. '
          'Promos, OTPs, and public social noise are skipped. '
          'Edit rules in lib/config/notification_filter.dart.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        for (final app in _allApps)
          Card(
            child: SwitchListTile(
              value: _enabledAppIds.contains(app.id),
              onChanged: (enabled) => _toggleMonitoredApp(app.id, enabled),
              title: Text(app.label),
              subtitle: Text(app.description),
            ),
          ),
      ],
    );
  }

  Widget _buildEntitiesTab() {
    if (_entities.isEmpty) {
      return const Center(child: Text('No entities stored yet.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _entities.length,
      itemBuilder: (context, index) {
        final entity = _entities[index];
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              radius: 12,
              backgroundColor: Neo4jGraphView.colorForType(entity.entityType),
              child: const SizedBox.shrink(),
            ),
            title: Text(entity.name),
            subtitle: Text(
              'Type: ${entity.entityType} • Event: ${entity.sourceEventId}\n${entity.updatedAt}',
            ),
            isThreeLine: true,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Edit node',
                  onPressed: entity.id == null
                      ? null
                      : () => _showEditEntityDialog(entity),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Delete entity',
                  onPressed: entity.id == null
                      ? null
                      : () => _confirmDelete(
                          title: 'Delete node "${entity.name}"?',
                          content: 'Linked facts and relationships for this node will also be removed.',
                          onConfirm: () => widget.kgService.database
                              .deleteEntity(entity.id!),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
