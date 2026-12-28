import 'package:sqflite_sqlcipher/sqflite.dart';

import 'encryption_service.dart';
import 'models.dart';

/// Encrypted local SQLite database (`personal_memory.db`) using SQLCipher.
///
/// Stores:
/// - `sources` (processing status, source metadata, timestamps, content hash)
/// - `entities` (deduplicated by `normalized_name`)
/// - `relationships` (deduplicated by `(subject_id, predicate, object_id)`)
/// - `facts` (deduplicated by `content_hash`)
class MemoryDatabase {
  MemoryDatabase({
    required this.dbPath,
    required this.encryptionService,
  });

  final String dbPath;
  final EncryptionService encryptionService;

  Database? _db;

  Future<Database> _open() async {
    if (_db != null && _db!.isOpen) return _db!;
    final password = await encryptionService.getDatabasePassword();
    _db = await openDatabase(
      dbPath,
      password: password,
      version: 2,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createSchema,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createEmbeddingsTable(db);
        }
      },
    );
    return _db!;
  }

  Future<void> initialize() async {
    await _open();
  }

  Future<void> _createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE sources (
        event_id TEXT PRIMARY KEY,
        filename TEXT NOT NULL,
        source TEXT NOT NULL,
        timestamp TEXT NOT NULL,
        status TEXT NOT NULL,
        error_message TEXT,
        content_hash TEXT NOT NULL,
        created_at TEXT NOT NULL,
        processed_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE entities (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        normalized_name TEXT NOT NULL UNIQUE,
        entity_type TEXT NOT NULL,
        source_event_id TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE relationships (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject_id INTEGER NOT NULL,
        predicate TEXT NOT NULL,
        object_id INTEGER NOT NULL,
        confidence REAL NOT NULL DEFAULT 1.0,
        source_event_id TEXT NOT NULL,
        timestamp TEXT NOT NULL,
        UNIQUE(subject_id, predicate, object_id),
        FOREIGN KEY (subject_id) REFERENCES entities(id) ON DELETE CASCADE,
        FOREIGN KEY (object_id) REFERENCES entities(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE facts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity_id INTEGER NOT NULL,
        attribute TEXT NOT NULL,
        value TEXT NOT NULL,
        statement TEXT NOT NULL,
        source_event_id TEXT NOT NULL,
        source_name TEXT NOT NULL,
        timestamp TEXT NOT NULL,
        content_hash TEXT NOT NULL UNIQUE,
        FOREIGN KEY (entity_id) REFERENCES entities(id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_entities_norm ON entities(normalized_name)',
    );
    await db.execute('CREATE INDEX idx_facts_entity ON facts(entity_id)');
    await db.execute('CREATE INDEX idx_facts_source ON facts(source_event_id)');

    await _createEmbeddingsTable(db);
  }

  Future<void> _createEmbeddingsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS embeddings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        source_event_id TEXT NOT NULL,
        source_name TEXT NOT NULL,
        filename TEXT NOT NULL,
        chunk_index INTEGER NOT NULL,
        content TEXT NOT NULL,
        vector_json TEXT NOT NULL,
        content_hash TEXT NOT NULL UNIQUE,
        timestamp TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_embeddings_source '
      'ON embeddings(source_event_id)',
    );
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  /// Returns true if an identical event ID or content hash was already processed.
  Future<bool> isDuplicateSource(String eventId, String contentHash) async {
    final db = await _open();
    final rows = await db.query(
      'sources',
      columns: ['event_id'],
      where: '(event_id = ? OR content_hash = ?) AND status = ?',
      whereArgs: [eventId, contentHash, SourceProcessingStatus.processed.name],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> upsertSource(MemorySource source) async {
    final db = await _open();
    await db.insert(
      'sources',
      source.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Inserts extracted entities, relationships, and facts inside one
  /// transaction. Returns counts of newly added records.
  Future<({int entitiesAdded, int relationshipsAdded, int factsAdded})>
  saveExtractedKnowledge({
    required ExtractedKnowledge knowledge,
    required ParsedDataFile sourceFile,
    required String contentHash,
  }) async {
    final db = await _open();
    final now = DateTime.now().toIso8601String();
    var entitiesAdded = 0;
    var relationshipsAdded = 0;
    var factsAdded = 0;

    await db.transaction((txn) async {
      Future<int> ensureEntity(String rawName, String type) async {
        final cleanName = rawName.trim();
        final norm = normalizeEntityKey(cleanName);
        if (norm.isEmpty) {
          throw ArgumentError('Entity name cannot be empty.');
        }

        final existing = await txn.query(
          'entities',
          where: 'normalized_name = ?',
          whereArgs: [norm],
          limit: 1,
        );
        if (existing.isNotEmpty) {
          final id = existing.first['id'] as int;
          await txn.update(
            'entities',
            {'updated_at': now},
            where: 'id = ?',
            whereArgs: [id],
          );
          return id;
        }

        entitiesAdded++;
        return txn.insert('entities', {
          'name': cleanName,
          'normalized_name': norm,
          'entity_type': type.trim().isEmpty ? 'concept' : type.trim(),
          'source_event_id': sourceFile.eventId,
          'created_at': sourceFile.timestamp,
          'updated_at': now,
        });
      }

      for (final entity in knowledge.entities) {
        if (normalizeEntityKey(entity.name).isEmpty) continue;
        await ensureEntity(entity.name, entity.type);
      }

      for (final rel in knowledge.relationships) {
        if (normalizeEntityKey(rel.subject).isEmpty ||
            normalizeEntityKey(rel.object).isEmpty ||
            rel.predicate.trim().isEmpty) {
          continue;
        }
        final subjectId = await ensureEntity(rel.subject, 'concept');
        final objectId = await ensureEntity(rel.object, 'concept');
        final predicate = rel.predicate.trim().toLowerCase();

        final existing = await txn.query(
          'relationships',
          columns: ['id'],
          where: 'subject_id = ? AND predicate = ? AND object_id = ?',
          whereArgs: [subjectId, predicate, objectId],
          limit: 1,
        );
        if (existing.isEmpty) {
          await txn.insert('relationships', {
            'subject_id': subjectId,
            'predicate': predicate,
            'object_id': objectId,
            'confidence': rel.confidence,
            'source_event_id': sourceFile.eventId,
            'timestamp': sourceFile.timestamp,
          });
          relationshipsAdded++;
        }
      }

      for (final fact in knowledge.facts) {
        if (normalizeEntityKey(fact.entity).isEmpty ||
            fact.statement.trim().isEmpty) {
          continue;
        }
        final entityId = await ensureEntity(fact.entity, 'concept');
        final factHash = EncryptionService.sha256Hex(
          '${normalizeEntityKey(fact.entity)}|'
          '${fact.attribute.trim().toLowerCase()}|'
          '${fact.value.trim().toLowerCase()}',
        );

        final existing = await txn.query(
          'facts',
          columns: ['id'],
          where: 'content_hash = ?',
          whereArgs: [factHash],
          limit: 1,
        );
        if (existing.isEmpty) {
          await txn.insert('facts', {
            'entity_id': entityId,
            'attribute': fact.attribute.trim(),
            'value': fact.value.trim(),
            'statement': fact.statement.trim(),
            'source_event_id': sourceFile.eventId,
            'source_name': sourceFile.source,
            'timestamp': sourceFile.timestamp,
            'content_hash': factHash,
          });
          factsAdded++;
        }
      }

      await txn.insert(
        'sources',
        {
          'event_id': sourceFile.eventId,
          'filename': sourceFile.filename,
          'source': sourceFile.source,
          'timestamp': sourceFile.timestamp,
          'status': SourceProcessingStatus.processed.name,
          'error_message': null,
          'content_hash': contentHash,
          'created_at': sourceFile.timestamp,
          'processed_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });

    return (
      entitiesAdded: entitiesAdded,
      relationshipsAdded: relationshipsAdded,
      factsAdded: factsAdded,
    );
  }

  Future<List<MemoryEntity>> getAllEntities() async {
    final db = await _open();
    final rows = await db.query('entities', orderBy: 'name COLLATE NOCASE ASC');
    return rows.map(MemoryEntity.fromMap).toList();
  }

  Future<List<MemoryRelationship>> getAllRelationships() async {
    final db = await _open();
    final rows = await db.rawQuery('''
      SELECT r.id, r.subject_id, r.predicate, r.object_id,
             r.confidence, r.source_event_id, r.timestamp,
             s.name AS subject_name, o.name AS object_name
      FROM relationships r
      JOIN entities s ON s.id = r.subject_id
      JOIN entities o ON o.id = r.object_id
      ORDER BY r.id DESC
    ''');
    return rows.map(MemoryRelationship.fromMap).toList();
  }

  Future<List<MemoryFact>> getAllFacts() async {
    final db = await _open();
    final rows = await db.rawQuery('''
      SELECT f.id, f.entity_id, f.attribute, f.value, f.statement,
             f.source_event_id, f.source_name, f.timestamp, f.content_hash,
             e.name AS entity_name
      FROM facts f
      JOIN entities e ON e.id = f.entity_id
      ORDER BY f.id DESC
    ''');
    return rows.map(MemoryFact.fromMap).toList();
  }

  Future<List<MemorySource>> getAllSources() async {
    final db = await _open();
    final rows = await db.query('sources', orderBy: 'timestamp DESC');
    return rows.map(MemorySource.fromMap).toList();
  }

  Future<int> saveEmbeddings({
    required List<MemoryEmbedding> embeddings,
    required ParsedDataFile sourceFile,
    required String contentHash,
  }) async {
    final db = await _open();
    final now = DateTime.now().toIso8601String();
    var added = 0;

    await db.transaction((txn) async {
      for (final emb in embeddings) {
        final existing = await txn.query(
          'embeddings',
          columns: ['id'],
          where: 'content_hash = ?',
          whereArgs: [emb.contentHash],
          limit: 1,
        );
        if (existing.isEmpty) {
          await txn.insert('embeddings', emb.toMap());
          added++;
        }
      }

      await txn.insert(
        'sources',
        {
          'event_id': sourceFile.eventId,
          'filename': sourceFile.filename,
          'source': sourceFile.source,
          'timestamp': sourceFile.timestamp,
          'status': SourceProcessingStatus.processed.name,
          'error_message': null,
          'content_hash': contentHash,
          'created_at': sourceFile.timestamp,
          'processed_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });

    return added;
  }

  Future<List<MemoryEmbedding>> getAllEmbeddings() async {
    final db = await _open();
    final rows = await db.query(
      'embeddings',
      orderBy: 'timestamp DESC, chunk_index ASC',
    );
    return rows.map(MemoryEmbedding.fromMap).toList();
  }

  Future<void> deleteEmbedding(int id) async {
    final db = await _open();
    await db.delete('embeddings', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> updateEmbedding({
    required int id,
    required String content,
    required String vectorJson,
    required String contentHash,
  }) async {
    final db = await _open();
    await db.update(
      'embeddings',
      {
        'content': content.trim(),
        'vector_json': vectorJson,
        'content_hash': contentHash,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteEmbeddingsBySource(String eventId) async {
    final db = await _open();
    await db.delete(
      'embeddings',
      where: 'source_event_id = ?',
      whereArgs: [eventId],
    );
  }

  Future<({int entities, int relationships, int facts, int embeddings})>
  getCounts() async {
    final db = await _open();
    final e =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM entities'),
        ) ??
        0;
    final r =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM relationships'),
        ) ??
        0;
    final f =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM facts'),
        ) ??
        0;
    final emb =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM embeddings'),
        ) ??
        0;
    return (entities: e, relationships: r, facts: f, embeddings: emb);
  }

  Future<void> deleteEntity(int id) async {
    final db = await _open();
    await db.delete('entities', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> updateEntity({
    required int id,
    required String name,
    required String entityType,
  }) async {
    final db = await _open();
    final cleanName = name.trim();
    final norm = normalizeEntityKey(cleanName);
    if (norm.isEmpty) {
      throw ArgumentError('Entity name cannot be empty.');
    }
    await db.update(
      'entities',
      {
        'name': cleanName,
        'normalized_name': norm,
        'entity_type': entityType.trim().isEmpty
            ? 'concept'
            : entityType.trim().toLowerCase(),
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Creates (or reuses) a target entity and links it from [sourceEntityId]
  /// with [predicate].
  Future<void> addNodeWithRelationship({
    required int sourceEntityId,
    required String predicate,
    required String targetName,
    required String targetType,
    bool reverseDirection = false,
  }) async {
    final db = await _open();
    final cleanTarget = targetName.trim();
    final cleanPredicate = predicate.trim().toLowerCase();
    final norm = normalizeEntityKey(cleanTarget);
    if (norm.isEmpty) {
      throw ArgumentError('Node name cannot be empty.');
    }
    if (cleanPredicate.isEmpty) {
      throw ArgumentError('Relationship label cannot be empty.');
    }
    final now = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      final existing = await txn.query(
        'entities',
        columns: ['id'],
        where: 'normalized_name = ?',
        whereArgs: [norm],
        limit: 1,
      );
      final int targetId;
      if (existing.isNotEmpty) {
        targetId = existing.first['id'] as int;
        await txn.update(
          'entities',
          {'updated_at': now},
          where: 'id = ?',
          whereArgs: [targetId],
        );
      } else {
        targetId = await txn.insert('entities', {
          'name': cleanTarget,
          'normalized_name': norm,
          'entity_type': targetType.trim().isEmpty
              ? 'concept'
              : targetType.trim().toLowerCase(),
          'source_event_id': 'MANUAL',
          'created_at': now,
          'updated_at': now,
        });
      }

      final subjectId = reverseDirection ? targetId : sourceEntityId;
      final objectId = reverseDirection ? sourceEntityId : targetId;

      final existingRel = await txn.query(
        'relationships',
        columns: ['id'],
        where: 'subject_id = ? AND predicate = ? AND object_id = ?',
        whereArgs: [subjectId, cleanPredicate, objectId],
        limit: 1,
      );
      if (existingRel.isEmpty) {
        await txn.insert('relationships', {
          'subject_id': subjectId,
          'predicate': cleanPredicate,
          'object_id': objectId,
          'confidence': 1.0,
          'source_event_id': 'MANUAL',
          'timestamp': now,
        });
      }
    });
  }

  /// Updates the predicate (and optionally direction/timestamp) of a
  /// relationship.
  Future<void> updateRelationship({
    required int id,
    required String predicate,
    bool swapDirection = false,
  }) async {
    final db = await _open();
    final cleanPredicate = predicate.trim().toLowerCase();
    if (cleanPredicate.isEmpty) {
      throw ArgumentError('Relationship label cannot be empty.');
    }

    await db.transaction((txn) async {
      final rows = await txn.query(
        'relationships',
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final row = rows.first;
      final subjectId = row['subject_id'] as int;
      final objectId = row['object_id'] as int;

      await txn.update(
        'relationships',
        {
          'predicate': cleanPredicate,
          if (swapDirection) 'subject_id': objectId,
          if (swapDirection) 'object_id': subjectId,
          'timestamp': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  Future<void> deleteRelationship(int id) async {
    final db = await _open();
    await db.delete('relationships', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteFact(int id) async {
    final db = await _open();
    await db.delete('facts', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteSourceAndMemories(String eventId) async {
    final db = await _open();
    await db.transaction((txn) async {
      await txn.delete(
        'facts',
        where: 'source_event_id = ?',
        whereArgs: [eventId],
      );
      await txn.delete(
        'relationships',
        where: 'source_event_id = ?',
        whereArgs: [eventId],
      );
      await txn.delete(
        'sources',
        where: 'event_id = ?',
        whereArgs: [eventId],
      );
    });
  }

  Future<void> clearAll() async {
    final db = await _open();
    await db.transaction((txn) async {
      await txn.delete('facts');
      await txn.delete('relationships');
      await txn.delete('entities');
      await txn.delete('embeddings');
      await txn.delete('sources');
    });
  }
}
