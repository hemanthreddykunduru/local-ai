import 'dart:io';
import 'dart:typed_data';

import 'package:agent_local/config/notification_filter.dart';
import 'package:agent_local/memory/encryption_service.dart';
import 'package:agent_local/memory/kg_service.dart';
import 'package:agent_local/memory/knowledge_extractor.dart';
import 'package:agent_local/memory/local_embedder.dart';
import 'package:agent_local/memory/models.dart';
import 'package:agent_local/memory/storage_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  EncryptionService createTestEncryption() {
    final key = Uint8List.fromList(List<int>.generate(32, (i) => i + 1));
    return EncryptionService(inMemoryKeyBytes: key);
  }

  group('EncryptionService', () {
    test('encrypts and decrypts text with AES-256-GCM', () async {
      final service = createTestEncryption();
      const plaintext = 'Rahul is working on Project Alpha.';

      final cipher = await service.encryptText(plaintext);
      expect(cipher.startsWith('ENC1:'), isTrue);
      expect(cipher.contains('Rahul'), isFalse);

      final decrypted = await service.decryptText(cipher);
      expect(decrypted, equals(plaintext));
    });

    test('rejects unencrypted payload', () async {
      final service = createTestEncryption();
      expect(
        () => service.decryptText('plain text'),
        throwsFormatException,
      );
    });
  });

  group('MemoryStorageManager', () {
    late Directory tempDir;
    late MemoryStorageManager storage;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('agent_local_test_');
      storage = MemoryStorageManager(
        encryptionService: createTestEncryption(),
        baseDirectoryOverride: tempDir,
      );
      await storage.initialize(seedSampleFiles: true);
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('creates PersonalAI directory layout and seeds encrypted files',
        () async {
      expect(await storage.pendingDir.exists(), isTrue);
      expect(await storage.processedDir.exists(), isTrue);
      expect(await storage.failedDir.exists(), isTrue);
      expect(await storage.databaseDir.exists(), isTrue);
      expect(await storage.modelsDir.exists(), isTrue);
      expect(await storage.logsDir.exists(), isTrue);

      final pending = await storage.listPendingFiles();
      expect(pending.length, 3);

      // Verify file on disk is encrypted at rest.
      final rawOnDisk = await pending.first.readAsString();
      expect(rawOnDisk.startsWith('ENC1:'), isTrue);
      expect(rawOnDisk.contains('Rahul'), isFalse);

      // Verify decryption + metadata parsing (sorted newest first).
      final plaintext = await storage.readDecryptedFile(pending.last);
      final parsed = MemoryStorageManager.parseDataFile(
        plaintext,
        '20261226_100501_001.txt',
      );
      expect(parsed.eventId, 'EVT_001');
      expect(parsed.source, 'Manual Input');
      expect(parsed.timestamp, '2026-12-26T10:05:01+05:30');
      expect(parsed.body, contains('Rahul is working on Project Alpha.'));
    });

    test('moves files between pending, failed, and back on retry', () async {
      final pending = await storage.listPendingFiles();
      final first = pending.first;

      await storage.moveToFailed(first);
      expect((await storage.listFailedFiles()).length, 1);
      expect((await storage.listPendingFiles()).length, 2);

      final retried = await storage.retryFailedFiles();
      expect(retried, 1);
      expect((await storage.listPendingFiles()).length, 3);
    });
  });

  group('KnowledgeExtractor', () {
    test('parses fenced JSON with trailing commas and validates output', () {
      const llmOutput = r'''
Here is the JSON:\n```json
{
  "entities": [
    {"name": "Rahul", "type": "person"},
    {"name": "Project Alpha", "type": "project"},
  ],
  "relationships": [
    {"subject": "Rahul", "predicate": "working on", "object": "Project Alpha"},
  ],
  "facts": [
    {
      "entity": "Project Alpha",
      "attribute": "deadline",
      "value": "15 January 2027",
      "statement": "The deadline for Project Alpha is 15 January 2027.",
    },
  ],
}
```
''';

      final extracted = KnowledgeExtractor.parseAndValidate(llmOutput);
      expect(extracted.entities.length, 2);
      expect(extracted.relationships.length, 1);
      expect(extracted.facts.length, 1);
      expect(extracted.facts.first.value, '15 January 2027');
    });

    test('throws FormatException when LLM output has no JSON', () {
      expect(
        () => KnowledgeExtractor.parseAndValidate('No JSON here.'),
        throwsFormatException,
      );
    });
  });

  group('KgService.buildMermaidGraph', () {
    test('builds valid flowchart LR syntax', () {
      const entities = [
        MemoryEntity(
          id: 1,
          name: 'Rahul',
          normalizedName: 'rahul',
          entityType: 'person',
          sourceEventId: 'EVT_001',
          createdAt: '',
          updatedAt: '',
        ),
        MemoryEntity(
          id: 2,
          name: 'Project Alpha',
          normalizedName: 'project alpha',
          entityType: 'project',
          sourceEventId: 'EVT_001',
          createdAt: '',
          updatedAt: '',
        ),
      ];
      const rels = [
        MemoryRelationship(
          id: 1,
          subjectId: 1,
          predicate: 'working on',
          objectId: 2,
          subjectName: 'Rahul',
          objectName: 'Project Alpha',
          sourceEventId: 'EVT_001',
          timestamp: '',
        ),
      ];

      final mermaid = KgService.buildMermaidGraph(entities, rels);
      expect(mermaid, startsWith('flowchart LR'));
      expect(mermaid, contains('E1["Rahul"]'));
      expect(mermaid, contains('E2["Project Alpha"]'));
      expect(mermaid, contains('E1 -- "working on" --> E2'));
    });
  });

  group('LocalEmbedder', () {
    test('chunks text and retrieves most relevant chunk via cosine similarity',
        () {
      const text =
          'Rahul works on Project Alpha and software development.\n\n'
          'The office cafeteria serves coffee and snacks every morning.';
      final chunks = LocalEmbedder.chunkText(text, maxChars: 65);
      expect(chunks.length, 2);

      final embeddings = [
        for (var i = 0; i < chunks.length; i++)
          MemoryEmbedding(
            id: i + 1,
            sourceEventId: 'EVT_T',
            sourceName: 'Test Note',
            filename: 'test.txt',
            chunkIndex: i,
            content: chunks[i],
            vectorJson: LocalEmbedder.encodeVector(
              LocalEmbedder.embed(chunks[i]),
            ),
            contentHash: 'hash_$i',
            timestamp: '',
          ),
      ];

      final results = LocalEmbedder.search(
        query: 'Who works on Project Alpha?',
        embeddings: embeddings,
      );
      expect(results, isNotEmpty);
      expect(results.first.embedding.content, contains('Project Alpha'));
    });
  });

  group('ExclusionRule', () {
    test('evaluates AND/OR with AND precedence and app scoping', () {
      const rule = ExclusionRule(
        id: 'r1',
        terms: [
          ExclusionTerm(word: 'EMI'),
          ExclusionTerm(word: 'payment', operator: FilterOperator.and),
          ExclusionTerm(word: 'loan', operator: FilterOperator.or),
        ],
        appIds: ['whatsapp'],
      );

      expect(rule.toDisplayExpression(), 'EMI AND payment OR loan');
      expect(rule.appliesToApp('whatsapp'), isTrue);
      expect(rule.appliesToApp('gmail'), isFalse);

      expect(rule.matchesText('Your EMI payment is due tomorrow'), isTrue);
      expect(rule.matchesText('EMI reminder only'), isFalse);
      expect(rule.matchesText('Pre-approved loan alert'), isTrue);

      final restored = ExclusionRule.fromJson(rule.toJson());
      expect(restored.toDisplayExpression(), rule.toDisplayExpression());
      expect(restored.appIds, ['whatsapp']);
    });
  });
}
