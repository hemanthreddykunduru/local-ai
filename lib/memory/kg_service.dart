import 'dart:io';

import 'package:path/path.dart' as p;

import 'encryption_service.dart';
import 'knowledge_extractor.dart';
import 'local_embedder.dart';
import 'memory_database.dart';
import 'models.dart';
import 'storage_manager.dart';

/// A scoped LLM runner that executes multiple sequential prompts inside ONE
/// conversation thread so the model retains context across chunks of the same
/// file. The caller closes/resets the thread when the scope finishes.
typedef LlmSessionRunner = Future<T> Function<T>(
  Future<T> Function(Future<String> Function(String prompt) sendPrompt) action,
);

class GroundedPromptResult {
  const GroundedPromptResult({
    required this.useKnowledgeGraph,
    required this.kgResult,
    required this.promptForLlm,
    this.directFallbackAnswer,
  });

  final bool useKnowledgeGraph;
  final KgQueryResult kgResult;
  final String promptForLlm;

  /// When non-null, we can return this grounded refusal directly without
  /// risking the 1B LLM hallucinating missing personal data.
  final String? directFallbackAnswer;
}

/// Orchestrates the offline Knowledge Graph pipeline:
/// - Reads encrypted pending `.txt` files
/// - Cleans & normalizes text
/// - Uses the existing LLM for entity/relationship/fact extraction
/// - Validates JSON output
/// - Saves into encrypted SQLite (`personal_memory.db`)
/// - Retrieves relevant KG context for user questions
class KgService {
  KgService({required this.storageManager, required this.database});

  final MemoryStorageManager storageManager;
  final MemoryDatabase database;

  static const Set<String> _stopWords = {
    'a',
    'an',
    'and',
    'are',
    'as',
    'at',
    'be',
    'by',
    'did',
    'do',
    'does',
    'for',
    'from',
    'how',
    'i',
    'in',
    'is',
    'it',
    'me',
    'my',
    'of',
    'on',
    'or',
    'please',
    's',
    'tell',
    'the',
    'this',
    'to',
    'was',
    'were',
    'what',
    'when',
    'where',
    'which',
    'who',
    'whom',
    'why',
    'with',
    'you',
    'your',
    'about',
    'can',
    'give',
    'know',
    'have',
    'has',
  };

  Future<MemoryStats> getStats() async {
    final counts = await database.getCounts();
    final pending = await storageManager.listPendingFiles();
    final processed = await storageManager.listProcessedFiles();
    final failed = await storageManager.listFailedFiles();
    return MemoryStats(
      entities: counts.entities,
      relationships: counts.relationships,
      facts: counts.facts,
      embeddings: counts.embeddings,
      pendingFiles: pending.length,
      processedFiles: processed.length,
      failedFiles: failed.length,
    );
  }

  /// Processes a single encrypted file into the Knowledge Graph using the
  /// existing LLM. Files longer than 512 characters are split into overlapping
  /// chunks and extracted sequentially **inside the same LLM thread** so
  /// context carries over between chunks. The thread is reset/closed once all
  /// chunks of this file complete. Deletes the file on success.
  Future<
    ({
      int entitiesAdded,
      int relationshipsAdded,
      int factsAdded,
      bool isDuplicate,
    })
  >
  processSingleFileToKg(
    File file, {
    required Future<String> Function(String extractionPrompt) runLlm,
    LlmSessionRunner? runInFileSession,
    bool Function()? isCancelled,
    void Function(String status)? onStatus,
    void Function(int current, int total)? onProgress,
  }) async {
    final filename = p.basename(file.path);
    ParsedDataFile? parsed;
    var contentHash = '';

    try {
      final plaintext = await storageManager.readDecryptedFile(file);
      parsed = MemoryStorageManager.parseDataFile(plaintext, filename);
      if (parsed.body.isEmpty) {
        throw const FormatException('File body is empty after cleaning.');
      }

      contentHash = EncryptionService.sha256Hex(parsed.body);
      final isDuplicate = await database.isDuplicateSource(
        parsed.eventId,
        contentHash,
      );
      if (isDuplicate) {
        if (await file.exists()) await file.delete();
        await storageManager.appendLog(
          'Skipped duplicate & deleted file: $filename (${parsed.eventId})',
        );
        return (
          entitiesAdded: 0,
          relationshipsAdded: 0,
          factsAdded: 0,
          isDuplicate: true,
        );
      }

      final chunks = parsed.body.length > 512
          ? LocalEmbedder.chunkText(
              parsed.body,
              maxChars: 512,
              overlapChars: 64,
            )
          : [parsed.body];

      var totalEntities = 0;
      var totalRels = 0;
      var totalFacts = 0;
      var succeededChunks = 0;

      final parsedFile = parsed;
      Future<void> runChunks(
        Future<String> Function(String prompt) sendPrompt,
      ) async {
        for (var i = 0; i < chunks.length; i++) {
          if (isCancelled?.call() ?? false) {
            return;
          }
          onProgress?.call(i, chunks.length);
          onStatus?.call(
            'Extracting "$filename" chunk ${i + 1}/${chunks.length} '
            '(same LLM thread)...',
          );
          final chunkFile = ParsedDataFile(
            eventId: chunks.length == 1
                ? parsedFile.eventId
                : '${parsedFile.eventId}_C${i + 1}',
            timestamp: parsedFile.timestamp,
            source: parsedFile.source,
            body: chunks[i],
            filename: filename,
          );
          final extractionPrompt = KnowledgeExtractor.buildExtractionPrompt(
            chunkFile,
          );
          final llmOutput = await sendPrompt(extractionPrompt);
          if (isCancelled?.call() ?? false) {
            return;
          }
          final knowledge = KnowledgeExtractor.parseAndValidate(llmOutput);

          final added = await database.saveExtractedKnowledge(
            knowledge: knowledge,
            sourceFile: parsedFile,
            contentHash: contentHash,
          );
          totalEntities += added.entitiesAdded;
          totalRels += added.relationshipsAdded;
          totalFacts += added.factsAdded;
          succeededChunks++;
          onProgress?.call(i + 1, chunks.length);
        }
      }

      if (runInFileSession != null) {
        await runInFileSession<void>(runChunks);
      } else {
        await runChunks(runLlm);
      }

      if (isCancelled?.call() ?? false) {
        return (
          entitiesAdded: totalEntities,
          relationshipsAdded: totalRels,
          factsAdded: totalFacts,
          isDuplicate: false,
        );
      }

      if (succeededChunks == 0) {
        throw const FormatException('No chunks yielded valid KG data.');
      }

      // Delete the file after successful processing into the KG.
      if (await file.exists()) {
        await file.delete();
      }
      await storageManager.appendLog(
        'Processed to KG & deleted $filename (${parsed.eventId}): '
        '+$totalEntities entities, +$totalRels relationships, '
        '+$totalFacts facts across $succeededChunks chunk(s).',
      );

      return (
        entitiesAdded: totalEntities,
        relationshipsAdded: totalRels,
        factsAdded: totalFacts,
        isDuplicate: false,
      );
    } catch (e) {
      await database.upsertSource(
        MemorySource(
          eventId:
              parsed?.eventId ?? 'EVT_${p.basenameWithoutExtension(filename)}',
          filename: filename,
          source: parsed?.source ?? 'Unknown',
          timestamp: parsed?.timestamp ?? DateTime.now().toIso8601String(),
          status: SourceProcessingStatus.failed,
          errorMessage: e.toString(),
          contentHash: contentHash,
          createdAt: DateTime.now().toIso8601String(),
        ),
      );
      if (await file.exists() &&
          file.parent.path != storageManager.failedDir.path) {
        await storageManager.moveToFailed(file);
      }
      await storageManager.appendLog('Failed KG processing $filename: $e');
      rethrow;
    }
  }

  /// Extracts entities, relationships, and facts from selected stored
  /// embedding chunks. Chunks belonging to the same source file share ONE
  /// LLM thread (so context is preserved across chunks); the thread resets
  /// before moving to the next file.
  ///
  /// Each chunk that is successfully saved to the KG is **automatically deleted
  /// from the `embeddings` table**. Pass [isCancelled] to stop cleanly between
  /// chunks when the user presses Cancel.
  Future<
    ({
      int entitiesAdded,
      int relationshipsAdded,
      int factsAdded,
      int processedChunks,
      bool cancelled,
      List<String> errors,
    })
  >
  processEmbeddingChunksToKg(
    List<MemoryEmbedding> chunks, {
    required Future<String> Function(String extractionPrompt) runLlm,
    LlmSessionRunner? runInFileSession,
    bool Function()? isCancelled,
    void Function(String status)? onStatus,
    void Function(int current, int total)? onProgress,
  }) async {
    var totalEntities = 0;
    var totalRels = 0;
    var totalFacts = 0;
    var processed = 0;
    var attempted = 0;
    final totalChunks = chunks.length;
    var cancelled = false;
    final errors = <String>[];

    // Group chunks by sourceEventId so each file gets its own persistent thread.
    final grouped = <String, List<MemoryEmbedding>>{};
    for (final chunk in chunks) {
      grouped.putIfAbsent(chunk.sourceEventId, () => []).add(chunk);
    }

    for (final entry in grouped.entries) {
      if (isCancelled?.call() ?? false) {
        cancelled = true;
        break;
      }

      final fileChunks = entry.value
        ..sort((a, b) => a.chunkIndex.compareTo(b.chunkIndex));

      Future<void> runGroup(
        Future<String> Function(String prompt) sendPrompt,
      ) async {
        for (var i = 0; i < fileChunks.length; i++) {
          if (isCancelled?.call() ?? false) {
            cancelled = true;
            return;
          }
          final chunk = fileChunks[i];
          onProgress?.call(attempted, totalChunks);
          onStatus?.call(
            'Extracting chunk ${i + 1}/${fileChunks.length} of ${chunk.filename} '
            '(same LLM thread)...',
          );
          try {
            final chunkFile = ParsedDataFile(
              eventId: '${chunk.sourceEventId}_E${chunk.chunkIndex + 1}',
              timestamp: chunk.timestamp,
              source: chunk.sourceName,
              body: chunk.content,
              filename: chunk.filename,
            );
            final prompt = KnowledgeExtractor.buildExtractionPrompt(chunkFile);
            final llmOutput = await sendPrompt(prompt);
            final knowledge = KnowledgeExtractor.parseAndValidate(llmOutput);

            final added = await database.saveExtractedKnowledge(
              knowledge: knowledge,
              sourceFile: chunkFile,
              contentHash: chunk.contentHash,
            );
            // Automatically remove the chunk from embeddings after KG save.
            if (chunk.id != null) {
              await database.deleteEmbedding(chunk.id!);
            }
            totalEntities += added.entitiesAdded;
            totalRels += added.relationshipsAdded;
            totalFacts += added.factsAdded;
            processed++;
          } catch (e) {
            errors.add('Chunk #${chunk.chunkIndex + 1}: $e');
          } finally {
            attempted++;
            onProgress?.call(attempted, totalChunks);
          }
        }
      }

      if (runInFileSession != null) {
        await runInFileSession<void>(runGroup);
      } else {
        await runGroup(runLlm);
      }

      if (cancelled) break;
    }

    return (
      entitiesAdded: totalEntities,
      relationshipsAdded: totalRels,
      factsAdded: totalFacts,
      processedChunks: processed,
      cancelled: cancelled,
      errors: errors,
    );
  }

  /// Chunks a single encrypted file, computes local offline embeddings, stores
  /// them in the encrypted SQLite `embeddings` table, and **deletes the file**
  /// on success.
  Future<({int chunksAdded, bool isDuplicate})> processSingleFileToEmbeddings(
    File file,
  ) async {
    final filename = p.basename(file.path);
    ParsedDataFile? parsed;
    var contentHash = '';

    try {
      final plaintext = await storageManager.readDecryptedFile(file);
      parsed = MemoryStorageManager.parseDataFile(plaintext, filename);
      if (parsed.body.isEmpty) {
        throw const FormatException('File body is empty after cleaning.');
      }

      contentHash = EncryptionService.sha256Hex(parsed.body);
      final chunks = LocalEmbedder.chunkText(parsed.body);
      if (chunks.isEmpty) {
        throw const FormatException('No text chunks could be created.');
      }

      final embeddings = <MemoryEmbedding>[];
      for (var i = 0; i < chunks.length; i++) {
        final chunk = chunks[i];
        final vector = LocalEmbedder.embed(chunk);
        final chunkHash = EncryptionService.sha256Hex(
          '${parsed.eventId}|$i|$chunk',
        );
        embeddings.add(
          MemoryEmbedding(
            sourceEventId: parsed.eventId,
            sourceName: parsed.source,
            filename: filename,
            chunkIndex: i,
            content: chunk,
            vectorJson: LocalEmbedder.encodeVector(vector),
            contentHash: chunkHash,
            timestamp: parsed.timestamp,
          ),
        );
      }

      final added = await database.saveEmbeddings(
        embeddings: embeddings,
        sourceFile: parsed,
        contentHash: contentHash,
      );

      // Delete the file after successful embedding storage.
      if (await file.exists()) {
        await file.delete();
      }
      await storageManager.appendLog(
        'Embedded & deleted $filename (${parsed.eventId}): +$added chunks.',
      );

      return (chunksAdded: added, isDuplicate: added == 0);
    } catch (e) {
      await database.upsertSource(
        MemorySource(
          eventId:
              parsed?.eventId ?? 'EVT_${p.basenameWithoutExtension(filename)}',
          filename: filename,
          source: parsed?.source ?? 'Unknown',
          timestamp: parsed?.timestamp ?? DateTime.now().toIso8601String(),
          status: SourceProcessingStatus.failed,
          errorMessage: e.toString(),
          contentHash: contentHash,
          createdAt: DateTime.now().toIso8601String(),
        ),
      );
      if (await file.exists() &&
          file.parent.path != storageManager.failedDir.path) {
        await storageManager.moveToFailed(file);
      }
      await storageManager.appendLog('Failed embedding $filename: $e');
      rethrow;
    }
  }

  /// Runs the full Phase 1 ingestion pipeline on all pending `.txt` files.
  /// Each file gets its own persistent LLM thread across its chunks, and the
  /// thread resets between files. Deletes each file after successful KG save.
  Future<ProcessReport> processPendingFiles({
    required Future<String> Function(String extractionPrompt) runLlm,
    LlmSessionRunner? runInFileSession,
    bool Function()? isCancelled,
    void Function(String status)? onStatus,
  }) async {
    final pendingFiles = await storageManager.listPendingFiles();
    if (pendingFiles.isEmpty) {
      return const ProcessReport(
        totalPending: 0,
        processedCount: 0,
        failedCount: 0,
        skippedDuplicates: 0,
        entitiesAdded: 0,
        relationshipsAdded: 0,
        factsAdded: 0,
        errors: [],
      );
    }

    var processedCount = 0;
    var failedCount = 0;
    var skippedDuplicates = 0;
    var entitiesAdded = 0;
    var relationshipsAdded = 0;
    var factsAdded = 0;
    final errors = <String>[];

    for (var i = 0; i < pendingFiles.length; i++) {
      if (isCancelled?.call() ?? false) {
        break;
      }
      final file = pendingFiles[i];
      final filename = p.basename(file.path);
      onStatus?.call(
        'Processing file ${i + 1}/${pendingFiles.length}: $filename',
      );

      try {
        final result = await processSingleFileToKg(
          file,
          runLlm: runLlm,
          runInFileSession: runInFileSession,
          isCancelled: isCancelled,
          onStatus: onStatus,
        );
        if (isCancelled?.call() ?? false) {
          break;
        }
        if (result.isDuplicate) {
          skippedDuplicates++;
        } else {
          entitiesAdded += result.entitiesAdded;
          relationshipsAdded += result.relationshipsAdded;
          factsAdded += result.factsAdded;
        }
        processedCount++;
      } catch (e) {
        failedCount++;
        errors.add('$filename: $e');
      }
    }

    return ProcessReport(
      totalPending: pendingFiles.length,
      processedCount: processedCount,
      failedCount: failedCount,
      skippedDuplicates: skippedDuplicates,
      entitiesAdded: entitiesAdded,
      relationshipsAdded: relationshipsAdded,
      factsAdded: factsAdded,
      errors: errors,
    );
  }

  /// Queries the Knowledge Graph for facts, relationships, and entities
  /// relevant to [question].
  Future<KgQueryResult> queryKnowledgeGraph(String question) async {
    final entities = await database.getAllEntities();
    final relationships = await database.getAllRelationships();
    final facts = await database.getAllFacts();
    final embeddings = await database.getAllEmbeddings();

    if (entities.isEmpty &&
        relationships.isEmpty &&
        facts.isEmpty &&
        embeddings.isEmpty) {
      return KgQueryResult.empty;
    }

    final keywords = extractKeywords(question);
    final lowerQ = question.toLowerCase();

    final matchedEntities = <int, MemoryEntity>{};
    for (final e in entities) {
      final norm = e.normalizedName;
      if (norm.isNotEmpty &&
          (lowerQ.contains(norm) ||
              keywords.any((k) => norm.contains(k) || k.contains(norm)))) {
        if (e.id != null) matchedEntities[e.id!] = e;
      }
    }

    // Score facts by entity match + keyword overlap.
    final scoredFacts = <({MemoryFact fact, int score})>[];
    for (final f in facts) {
      var score = 0;
      if (matchedEntities.containsKey(f.entityId)) {
        score += 4;
      }
      final haystack =
          '${f.entityName} ${f.attribute} ${f.value} ${f.statement}'
              .toLowerCase();
      for (final kw in keywords) {
        if (haystack.contains(kw)) {
          score +=
              (f.attribute.toLowerCase().contains(kw) ||
                  f.value.toLowerCase().contains(kw))
              ? 3
              : 2;
        }
      }
      if (score > 0) {
        scoredFacts.add((fact: f, score: score));
      }
    }
    scoredFacts.sort((a, b) => b.score.compareTo(a.score));

    // Score relationships similarly.
    final scoredRels = <({MemoryRelationship rel, int score})>[];
    for (final r in relationships) {
      var score = 0;
      if (matchedEntities.containsKey(r.subjectId) ||
          matchedEntities.containsKey(r.objectId)) {
        score += 3;
      }
      final haystack = '${r.subjectName} ${r.predicate} ${r.objectName}'
          .toLowerCase();
      for (final kw in keywords) {
        if (haystack.contains(kw)) {
          score += 2;
        }
      }
      if (score > 0) {
        scoredRels.add((rel: r, score: score));
      }
    }
    scoredRels.sort((a, b) => b.score.compareTo(a.score));

    final embeddingMatches = LocalEmbedder.search(
      query: question,
      embeddings: embeddings,
      topK: 5,
      minScore: 0.22,
    );

    // Fallback: if embeddings exist and vector score was low, also match by
    // direct keyword overlap in chunk text so stored file notes are found.
    final resolvedEmbeddingMatches = embeddingMatches.isNotEmpty
        ? embeddingMatches
        : [
            for (final emb in embeddings)
              if (keywords.any((kw) => emb.content.toLowerCase().contains(kw)))
                EmbeddingChunkMatch(embedding: emb, score: 0.1),
          ].take(5).toList();

    return KgQueryResult(
      entities: matchedEntities.values.toList(),
      relationships: scoredRels.take(12).map((e) => e.rel).toList(),
      facts: scoredFacts.take(12).map((e) => e.fact).toList(),
      matchedKeywords: keywords,
      embeddingMatches: resolvedEmbeddingMatches,
    );
  }

  static const Set<String> _greetingWords = {
    'hi',
    'hii',
    'hello',
    'hey',
    'hola',
    'namaste',
    'yo',
    'sup',
    'thanks',
    'thank',
    'bye',
    'goodbye',
    'ok',
    'okay',
    'cool',
    'great',
    'nice',
    'good',
    'morning',
    'afternoon',
    'evening',
    'night',
  };

  bool _isCasualOrGreeting(String question) {
    final cleaned = question
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .trim();
    if (cleaned.isEmpty) return true;
    final words = cleaned.split(RegExp(r'\s+'));
    if (words.length <= 4 && words.every(_greetingWords.contains)) {
      return true;
    }
    if (cleaned.startsWith('how are you') ||
        cleaned.startsWith('who are you') ||
        cleaned.startsWith('what can you do')) {
      return true;
    }
    return false;
  }

  /// Checks whether the question asks about stored personal knowledge or a
  /// known entity, and constructs a grounded LLM prompt from KG + embeddings.
  /// Casual greetings and general questions bypass strict KG gating so the
  /// LLM responds naturally.
  Future<GroundedPromptResult> buildGroundedPrompt(String userQuestion) async {
    if (_isCasualOrGreeting(userQuestion)) {
      return GroundedPromptResult(
        useKnowledgeGraph: false,
        kgResult: KgQueryResult.empty,
        promptForLlm: userQuestion,
      );
    }

    final kgResult = await queryKnowledgeGraph(userQuestion);
    final keywords = extractKeywords(userQuestion);
    final matchedKnownEntity = kgResult.entities.isNotEmpty;
    final hasAnySpecificAttributeMiss = _isMissingSpecificAttribute(
      userQuestion,
      keywords,
      kgResult,
    );

    if (matchedKnownEntity && hasAnySpecificAttributeMiss) {
      return GroundedPromptResult(
        useKnowledgeGraph: true,
        kgResult: kgResult,
        promptForLlm: userQuestion,
        directFallbackAnswer: 'Information not available in memory.',
      );
    }

    if (kgResult.hasMatches) {
      final contextBlock = kgResult.buildContextBlock();
      final prompt =
          '''
Use the Memory Context below to help answer the user's question if it is relevant.
Do NOT mention file names, event IDs, or internal source tags.
If the Memory Context is not relevant to the question (for example, a general knowledge question), answer normally using your own knowledge.

Memory Context:
$contextBlock

User Question: $userQuestion
''';
      return GroundedPromptResult(
        useKnowledgeGraph: true,
        kgResult: kgResult,
        promptForLlm: prompt,
      );
    }

    return GroundedPromptResult(
      useKnowledgeGraph: false,
      kgResult: kgResult,
      promptForLlm: userQuestion,
    );
  }

  /// Detects questions asking about a specific attribute (like "salary",
  /// "phone", "address", "age", "email") of a known entity when none of the
  /// retrieved facts/relationships actually mention that attribute.
  bool _isMissingSpecificAttribute(
    String question,
    List<String> keywords,
    KgQueryResult kgResult,
  ) {
    const strictAttributes = {
      'salary',
      'income',
      'pay',
      'wage',
      'compensation',
      'phone',
      'mobile',
      'email',
      'address',
      'password',
      'age',
      'birthday',
      'dob',
    };
    final requested = keywords.where(strictAttributes.contains).toList();
    if (requested.isEmpty) return false;

    final corpus = [
      for (final f in kgResult.facts)
        '${f.attribute} ${f.value} ${f.statement}'.toLowerCase(),
      for (final r in kgResult.relationships)
        '${r.subjectName} ${r.predicate} ${r.objectName}'.toLowerCase(),
    ].join(' ');

    return requested.every((attr) => !corpus.contains(attr));
  }

  static List<String> extractKeywords(String text) {
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((word) => word.length > 1 && !_stopWords.contains(word))
        .toSet()
        .toList();
  }

  /// Generates Mermaid `flowchart LR` source for visualizing the KG offline.
  static String buildMermaidGraph(
    List<MemoryEntity> entities,
    List<MemoryRelationship> relationships,
  ) {
    if (entities.isEmpty && relationships.isEmpty) {
      return '';
    }
    final buffer = StringBuffer('flowchart LR\n');
    final nodeIds = <int, String>{};

    String safeLabel(String input) {
      return input
          .replaceAll('"', "'")
          .replaceAll('[', '(')
          .replaceAll(']', ')')
          .replaceAll('\n', ' ')
          .trim();
    }

    for (final e in entities.take(25)) {
      if (e.id == null) continue;
      final nid = 'E${e.id}';
      nodeIds[e.id!] = nid;
      buffer.writeln('  $nid["${safeLabel(e.name)}"]');
    }

    for (final r in relationships.take(40)) {
      final sId = nodeIds[r.subjectId] ?? 'E${r.subjectId}';
      final oId = nodeIds[r.objectId] ?? 'E${r.objectId}';
      final label = safeLabel(r.predicate);
      if (label.isNotEmpty) {
        buffer.writeln('  $sId -- "$label" --> $oId');
      } else {
        buffer.writeln('  $sId --> $oId');
      }
    }

    return buffer.toString().trim();
  }
}
