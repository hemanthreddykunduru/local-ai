/// Data models for the encrypted local Knowledge Graph and ingestion pipeline.
class MemoryEntity {
  const MemoryEntity({
    this.id,
    required this.name,
    required this.normalizedName,
    required this.entityType,
    required this.sourceEventId,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String name;
  final String normalizedName;
  final String entityType;
  final String sourceEventId;
  final String createdAt;
  final String updatedAt;

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'name': name,
    'normalized_name': normalizedName,
    'entity_type': entityType,
    'source_event_id': sourceEventId,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  factory MemoryEntity.fromMap(Map<String, Object?> map) => MemoryEntity(
    id: map['id'] as int?,
    name: map['name'] as String,
    normalizedName: map['normalized_name'] as String,
    entityType: map['entity_type'] as String? ?? 'concept',
    sourceEventId: map['source_event_id'] as String? ?? '',
    createdAt: map['created_at'] as String? ?? '',
    updatedAt: map['updated_at'] as String? ?? '',
  );
}

class MemoryRelationship {
  const MemoryRelationship({
    this.id,
    required this.subjectId,
    required this.predicate,
    required this.objectId,
    this.subjectName = '',
    this.objectName = '',
    this.confidence = 1.0,
    required this.sourceEventId,
    required this.timestamp,
  });

  final int? id;
  final int subjectId;
  final String predicate;
  final int objectId;
  final String subjectName;
  final String objectName;
  final double confidence;
  final String sourceEventId;
  final String timestamp;

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'subject_id': subjectId,
    'predicate': predicate,
    'object_id': objectId,
    'confidence': confidence,
    'source_event_id': sourceEventId,
    'timestamp': timestamp,
  };

  factory MemoryRelationship.fromMap(Map<String, Object?> map) =>
      MemoryRelationship(
        id: map['id'] as int?,
        subjectId: map['subject_id'] as int,
        predicate: map['predicate'] as String,
        objectId: map['object_id'] as int,
        subjectName: map['subject_name'] as String? ?? '',
        objectName: map['object_name'] as String? ?? '',
        confidence: (map['confidence'] as num?)?.toDouble() ?? 1.0,
        sourceEventId: map['source_event_id'] as String? ?? '',
        timestamp: map['timestamp'] as String? ?? '',
      );
}

class MemoryFact {
  const MemoryFact({
    this.id,
    required this.entityId,
    this.entityName = '',
    required this.attribute,
    required this.value,
    required this.statement,
    required this.sourceEventId,
    required this.sourceName,
    required this.timestamp,
    required this.contentHash,
  });

  final int? id;
  final int entityId;
  final String entityName;
  final String attribute;
  final String value;
  final String statement;
  final String sourceEventId;
  final String sourceName;
  final String timestamp;
  final String contentHash;

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'entity_id': entityId,
    'attribute': attribute,
    'value': value,
    'statement': statement,
    'source_event_id': sourceEventId,
    'source_name': sourceName,
    'timestamp': timestamp,
    'content_hash': contentHash,
  };

  factory MemoryFact.fromMap(Map<String, Object?> map) => MemoryFact(
    id: map['id'] as int?,
    entityId: map['entity_id'] as int,
    entityName: map['entity_name'] as String? ?? '',
    attribute: map['attribute'] as String? ?? '',
    value: map['value'] as String? ?? '',
    statement: map['statement'] as String? ?? '',
    sourceEventId: map['source_event_id'] as String? ?? '',
    sourceName: map['source_name'] as String? ?? '',
    timestamp: map['timestamp'] as String? ?? '',
    contentHash: map['content_hash'] as String? ?? '',
  );
}

enum SourceProcessingStatus { pending, processed, failed }

class MemorySource {
  const MemorySource({
    required this.eventId,
    required this.filename,
    required this.source,
    required this.timestamp,
    required this.status,
    this.errorMessage,
    required this.contentHash,
    required this.createdAt,
    this.processedAt,
  });

  final String eventId;
  final String filename;
  final String source;
  final String timestamp;
  final SourceProcessingStatus status;
  final String? errorMessage;
  final String contentHash;
  final String createdAt;
  final String? processedAt;

  Map<String, Object?> toMap() => {
    'event_id': eventId,
    'filename': filename,
    'source': source,
    'timestamp': timestamp,
    'status': status.name,
    'error_message': errorMessage,
    'content_hash': contentHash,
    'created_at': createdAt,
    'processed_at': processedAt,
  };

  factory MemorySource.fromMap(Map<String, Object?> map) {
    final statusStr = map['status'] as String? ?? 'pending';
    final status = SourceProcessingStatus.values.firstWhere(
      (s) => s.name == statusStr,
      orElse: () => SourceProcessingStatus.pending,
    );
    return MemorySource(
      eventId: map['event_id'] as String,
      filename: map['filename'] as String? ?? '',
      source: map['source'] as String? ?? '',
      timestamp: map['timestamp'] as String? ?? '',
      status: status,
      errorMessage: map['error_message'] as String?,
      contentHash: map['content_hash'] as String? ?? '',
      createdAt: map['created_at'] as String? ?? '',
      processedAt: map['processed_at'] as String?,
    );
  }
}

class ParsedDataFile {
  const ParsedDataFile({
    required this.eventId,
    required this.timestamp,
    required this.source,
    required this.body,
    required this.filename,
  });

  final String eventId;
  final String timestamp;
  final String source;
  final String body;
  final String filename;
}

class ExtractedEntity {
  const ExtractedEntity({required this.name, required this.type});

  final String name;
  final String type;
}

class ExtractedRelationship {
  const ExtractedRelationship({
    required this.subject,
    required this.predicate,
    required this.object,
    this.confidence = 1.0,
  });

  final String subject;
  final String predicate;
  final String object;
  final double confidence;
}

class ExtractedFact {
  const ExtractedFact({
    required this.entity,
    required this.attribute,
    required this.value,
    required this.statement,
  });

  final String entity;
  final String attribute;
  final String value;
  final String statement;
}

class ExtractedKnowledge {
  const ExtractedKnowledge({
    required this.entities,
    required this.relationships,
    required this.facts,
  });

  final List<ExtractedEntity> entities;
  final List<ExtractedRelationship> relationships;
  final List<ExtractedFact> facts;

  bool get isEmpty =>
      entities.isEmpty && relationships.isEmpty && facts.isEmpty;
}

class MemoryEmbedding {
  const MemoryEmbedding({
    this.id,
    required this.sourceEventId,
    required this.sourceName,
    required this.filename,
    required this.chunkIndex,
    required this.content,
    required this.vectorJson,
    required this.contentHash,
    required this.timestamp,
  });

  final int? id;
  final String sourceEventId;
  final String sourceName;
  final String filename;
  final int chunkIndex;
  final String content;
  final String vectorJson;
  final String contentHash;
  final String timestamp;

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'source_event_id': sourceEventId,
    'source_name': sourceName,
    'filename': filename,
    'chunk_index': chunkIndex,
    'content': content,
    'vector_json': vectorJson,
    'content_hash': contentHash,
    'timestamp': timestamp,
  };

  factory MemoryEmbedding.fromMap(Map<String, Object?> map) => MemoryEmbedding(
    id: map['id'] as int?,
    sourceEventId: map['source_event_id'] as String? ?? '',
    sourceName: map['source_name'] as String? ?? '',
    filename: map['filename'] as String? ?? '',
    chunkIndex: map['chunk_index'] as int? ?? 0,
    content: map['content'] as String? ?? '',
    vectorJson: map['vector_json'] as String? ?? '[]',
    contentHash: map['content_hash'] as String? ?? '',
    timestamp: map['timestamp'] as String? ?? '',
  );
}

class EmbeddingChunkMatch {
  const EmbeddingChunkMatch({
    required this.embedding,
    required this.score,
  });

  final MemoryEmbedding embedding;
  final double score;
}

class MemoryStats {
  const MemoryStats({
    required this.entities,
    required this.relationships,
    required this.facts,
    required this.embeddings,
    required this.pendingFiles,
    required this.processedFiles,
    required this.failedFiles,
  });

  final int entities;
  final int relationships;
  final int facts;
  final int embeddings;
  final int pendingFiles;
  final int processedFiles;
  final int failedFiles;

  static const empty = MemoryStats(
    entities: 0,
    relationships: 0,
    facts: 0,
    embeddings: 0,
    pendingFiles: 0,
    processedFiles: 0,
    failedFiles: 0,
  );
}

class ProcessReport {
  const ProcessReport({
    required this.totalPending,
    required this.processedCount,
    required this.failedCount,
    required this.skippedDuplicates,
    required this.entitiesAdded,
    required this.relationshipsAdded,
    required this.factsAdded,
    required this.errors,
  });

  final int totalPending;
  final int processedCount;
  final int failedCount;
  final int skippedDuplicates;
  final int entitiesAdded;
  final int relationshipsAdded;
  final int factsAdded;
  final List<String> errors;

  String toSummary() {
    if (totalPending == 0) {
      return 'No pending files to process.';
    }
    final parts = <String>[
      'Processed $processedCount/$totalPending file(s)',
      if (skippedDuplicates > 0) '$skippedDuplicates duplicate(s) skipped',
      if (failedCount > 0) '$failedCount failed (retained for retry)',
      '+$entitiesAdded entities, +$relationshipsAdded links, +$factsAdded facts',
    ];
    return parts.join(' • ');
  }
}

class KgQueryResult {
  const KgQueryResult({
    required this.entities,
    required this.relationships,
    required this.facts,
    required this.matchedKeywords,
    this.embeddingMatches = const [],
  });

  final List<MemoryEntity> entities;
  final List<MemoryRelationship> relationships;
  final List<MemoryFact> facts;
  final List<String> matchedKeywords;
  final List<EmbeddingChunkMatch> embeddingMatches;

  bool get hasMatches =>
      facts.isNotEmpty ||
      relationships.isNotEmpty ||
      embeddingMatches.isNotEmpty;

  static const empty = KgQueryResult(
    entities: [],
    relationships: [],
    facts: [],
    matchedKeywords: [],
    embeddingMatches: [],
  );

  String buildContextBlock() {
    final buffer = StringBuffer();
    if (facts.isNotEmpty) {
      buffer.writeln('Facts:');
      for (final fact in facts) {
        buffer.writeln('- ${fact.statement}');
      }
    }
    if (relationships.isNotEmpty) {
      buffer.writeln('Relationships:');
      for (final rel in relationships) {
        buffer.writeln(
          '- ${rel.subjectName} ${rel.predicate} ${rel.objectName}.',
        );
      }
    }
    if (embeddingMatches.isNotEmpty) {
      buffer.writeln('Additional Notes:');
      for (final match in embeddingMatches) {
        buffer.writeln('- ${match.embedding.content}');
      }
    }
    return buffer.toString().trim();
  }

  List<String> get uniqueSources {
    final seen = <String>{};
    final out = <String>[];
    for (final f in facts) {
      final label = '${f.sourceName} (${f.sourceEventId})';
      if (seen.add(label)) out.add(label);
    }
    for (final r in relationships) {
      final label = r.sourceEventId;
      if (label.isNotEmpty && seen.add(label)) {
        out.add('Event $label');
      }
    }
    for (final m in embeddingMatches) {
      final label = '${m.embedding.filename} (Embedding)';
      if (seen.add(label)) out.add(label);
    }
    return out;
  }
}

String normalizeEntityKey(String raw) {
  return raw
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'[^a-z0-9 ]'), '');
}
