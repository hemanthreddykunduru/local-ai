import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'encryption_service.dart';
import 'models.dart';

/// Manages the private application folder structure:
///
/// ```
/// PersonalAI/
/// ├── data/
/// │   ├── pending/
/// │   ├── processed/
/// │   └── failed/
/// ├── database/
/// │   └── personal_memory.db
/// ├── models/
/// └── logs/
/// ```
///
/// All `.txt` files stored inside `data/` are encrypted at rest using
/// AES-256-GCM via [EncryptionService].
class MemoryStorageManager {
  MemoryStorageManager({
    required this.encryptionService,
    this.baseDirectoryOverride,
  });

  final EncryptionService encryptionService;
  final Directory? baseDirectoryOverride;

  Directory? _rootDir;
  Directory? _pendingDir;
  Directory? _processedDir;
  Directory? _failedDir;
  Directory? _databaseDir;
  Directory? _modelsDir;
  Directory? _logsDir;

  bool _initialized = false;

  Directory get rootDir => _rootDir!;
  Directory get pendingDir => _pendingDir!;
  Directory get processedDir => _processedDir!;
  Directory get failedDir => _failedDir!;
  Directory get databaseDir => _databaseDir!;
  Directory get modelsDir => _modelsDir!;
  Directory get logsDir => _logsDir!;

  String get databasePath => p.join(databaseDir.path, 'personal_memory.db');

  Future<void> initialize({bool seedSampleFiles = false}) async {
    if (_initialized) return;

    await encryptionService.initialize();
    final appBase =
        baseDirectoryOverride ?? await getApplicationDocumentsDirectory();

    _rootDir = Directory(p.join(appBase.path, 'PersonalAI'));
    _pendingDir = Directory(p.join(_rootDir!.path, 'data', 'pending'));
    _processedDir = Directory(p.join(_rootDir!.path, 'data', 'processed'));
    _failedDir = Directory(p.join(_rootDir!.path, 'data', 'failed'));
    _databaseDir = Directory(p.join(_rootDir!.path, 'database'));
    _modelsDir = Directory(p.join(_rootDir!.path, 'models'));
    _logsDir = Directory(p.join(_rootDir!.path, 'logs'));

    for (final dir in [
      _rootDir!,
      _pendingDir!,
      _processedDir!,
      _failedDir!,
      _databaseDir!,
      _modelsDir!,
      _logsDir!,
    ]) {
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
    }

    _initialized = true;

    if (seedSampleFiles) {
      await _seedInitialSamplesIfNeeded();
    }
  }

  /// Creates the initial encrypted sample `.txt` files once on first launch.
  Future<void> _seedInitialSamplesIfNeeded() async {
    final seedMarker = File(p.join(_logsDir!.path, '.samples_seeded_v1'));
    if (await seedMarker.exists()) return;

    const samples = <({String filename, String content})>[
      (
        filename: '20261226_100501_001.txt',
        content:
            'Event ID: EVT_001\n'
            'Timestamp: 2026-12-26T10:05:01+05:30\n'
            'Source: Manual Input\n'
            '\n'
            'Rahul is working on Project Alpha.\n'
            'The project deadline is 15 January 2027.\n'
            'Rahul is responsible for software development.\n',
      ),
      (
        filename: '20261226_101530_002.txt',
        content:
            'Event ID: EVT_002\n'
            'Timestamp: 2026-12-26T10:15:30+05:30\n'
            'Source: Team Meeting Notes\n'
            '\n'
            'Priya is the project manager for Project Alpha.\n'
            'Project Alpha uses Flutter and SQLite.\n'
            'The client demo for Project Alpha is scheduled for 5 January 2027.\n',
      ),
      (
        filename: '20261226_103245_003.txt',
        content:
            'Event ID: EVT_003\n'
            'Timestamp: 2026-12-26T10:32:45+05:30\n'
            'Source: Personal Note\n'
            '\n'
            'Rahul works in the Bengaluru office.\n'
            'Rahul reports to Priya.\n',
      ),
    ];

    for (final sample in samples) {
      final target = File(p.join(_pendingDir!.path, sample.filename));
      final processedCopy = File(
        p.join(_processedDir!.path, sample.filename),
      );
      if (!await target.exists() && !await processedCopy.exists()) {
        final encrypted = await encryptionService.encryptText(sample.content);
        await target.writeAsString(encrypted, flush: true);
      }
    }

    await seedMarker.writeAsString(
      DateTime.now().toIso8601String(),
      flush: true,
    );
    await appendLog('Seeded ${samples.length} encrypted sample pending files.');
  }

  /// Writes a new encrypted `.txt` file into `PersonalAI/data/pending/`.
  Future<File> writeEncryptedPendingFile({
    required String source,
    required String body,
    String? eventId,
    DateTime? timestamp,
  }) async {
    final now = timestamp ?? DateTime.now();
    final iso = _formatLocalIso(now);
    final stamp =
        '${now.year.toString().padLeft(4, '0')}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}'
        '${now.second.toString().padLeft(2, '0')}';
    final suffix = (now.millisecond % 1000).toString().padLeft(3, '0');
    final cleanSource = source.trim().isEmpty ? 'Manual Input' : source.trim();
    final safeSourcePrefix = cleanSource
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    final prefix = safeSourcePrefix.isEmpty ? 'Manual' : safeSourcePrefix;
    final resolvedEventId = eventId ?? 'EVT_${stamp}_$suffix';
    final filename = '${prefix}_${stamp}_$suffix.txt';

    final logicalContent =
        'Event ID: $resolvedEventId\n'
        'Timestamp: $iso\n'
        'Source: $cleanSource\n'
        '\n'
        '${body.trim()}\n';

    final encrypted = await encryptionService.encryptText(logicalContent);
    final file = File(p.join(_pendingDir!.path, filename));
    await file.writeAsString(encrypted, flush: true);
    await appendLog('Created encrypted pending file: $filename ($resolvedEventId)');
    return file;
  }

  Future<List<File>> listPendingFiles() => _listTxtFiles(_pendingDir!);
  Future<List<File>> listProcessedFiles() => _listTxtFiles(_processedDir!);
  Future<List<File>> listFailedFiles() => _listTxtFiles(_failedDir!);

  Future<List<File>> _listTxtFiles(Directory dir) async {
    if (!await dir.exists()) return const [];
    final entities = await dir.list().toList();
    final files = entities
        .whereType<File>()
        .where((f) => f.path.toLowerCase().endsWith('.txt'))
        .toList()
      ..sort((a, b) => p.basename(b.path).compareTo(p.basename(a.path)));
    return files;
  }

  Future<String> readDecryptedFile(File file) async {
    final encrypted = await file.readAsString();
    return encryptionService.decryptText(encrypted);
  }

  Future<File> moveToProcessed(File file) => _moveFile(file, _processedDir!);
  Future<File> moveToFailed(File file) => _moveFile(file, _failedDir!);

  Future<int> retryFailedFiles() async {
    final failed = await listFailedFiles();
    for (final file in failed) {
      await _moveFile(file, _pendingDir!);
    }
    if (failed.isNotEmpty) {
      await appendLog('Moved ${failed.length} failed file(s) back to pending.');
    }
    return failed.length;
  }

  Future<File> _moveFile(File file, Directory destinationDir) async {
    final targetPath = p.join(destinationDir.path, p.basename(file.path));
    final target = File(targetPath);
    if (await target.exists()) {
      await target.delete();
    }
    return file.rename(targetPath);
  }

  /// Appends an encrypted log line to `PersonalAI/logs/pipeline.log`.
  Future<void> appendLog(String message) async {
    final logFile = File(p.join(_logsDir!.path, 'pipeline.log'));
    final line = '[${DateTime.now().toIso8601String()}] $message';
    final encryptedLine = await encryptionService.encryptText(line);
    await logFile.writeAsString(
      '$encryptedLine\n',
      mode: FileMode.append,
      flush: true,
    );
  }

  /// Parses the logical plain text of a data `.txt` file into metadata + body.
  static ParsedDataFile parseDataFile(String plaintext, String filename) {
    final normalized = plaintext
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .trim();
    final lines = normalized.split('\n');

    String eventId = '';
    String timestamp = '';
    String source = '';
    var bodyStartIndex = 0;

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) {
        bodyStartIndex = i + 1;
        break;
      }
      final lower = line.toLowerCase();
      if (lower.startsWith('event id:')) {
        eventId = line.substring('event id:'.length).trim();
        bodyStartIndex = i + 1;
      } else if (lower.startsWith('timestamp:')) {
        timestamp = line.substring('timestamp:'.length).trim();
        bodyStartIndex = i + 1;
      } else if (lower.startsWith('source:')) {
        source = line.substring('source:'.length).trim();
        bodyStartIndex = i + 1;
      } else {
        bodyStartIndex = i;
        break;
      }
    }

    final rawBody = lines.skip(bodyStartIndex).join('\n');
    final cleanedBody = cleanAndNormalize(rawBody);

    return ParsedDataFile(
      eventId: eventId.isNotEmpty
          ? eventId
          : 'EVT_${p.basenameWithoutExtension(filename)}',
      timestamp: timestamp.isNotEmpty
          ? timestamp
          : DateTime.now().toIso8601String(),
      source: source.isNotEmpty ? source : 'Manual Input',
      body: cleanedBody,
      filename: filename,
    );
  }

  /// Cleans and normalizes incoming text before passing it to the LLM.
  static String cleanAndNormalize(String raw) {
    return raw
        .replaceAll(r'\r\n', '\n')
        .replaceAll(r'\n', '\n')
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), '')
        .split('\n')
        .map((line) => line.replaceAll(RegExp(r'[ \t]+'), ' ').trim())
        .where((line) => line.isNotEmpty)
        .join('\n')
        .trim();
  }

  static String _formatLocalIso(DateTime dt) {
    final offset = dt.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final absHours = offset.inHours.abs().toString().padLeft(2, '0');
    final absMins = (offset.inMinutes.abs() % 60).toString().padLeft(2, '0');
    return '${dt.year.toString().padLeft(4, '0')}-'
        '${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')}T'
        '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}:'
        '${dt.second.toString().padLeft(2, '0')}'
        '$sign$absHours:$absMins';
  }
}
