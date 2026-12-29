import 'dart:convert';

import 'models.dart';

/// Builds extraction prompts for the existing on-device LLM and validates the
/// returned JSON into [ExtractedKnowledge].
class KnowledgeExtractor {
  const KnowledgeExtractor._();

  static const Set<String> _ignoredEntityNames = {
    'it',
    'he',
    'she',
    'they',
    'we',
    'you',
    'i',
    'this',
    'that',
    'these',
    'those',
    'there',
    'here',
    'text',
    'file',
    'document',
    'note',
    'info',
    'information',
    'data',
    'user',
    'entity',
    'object',
    'subject',
    'unknown',
    'none',
    'n/a',
  };

  /// Prompt sent to Gemma 3 1B to extract accurate entities, relationships,
  /// and facts from a single short text chunk (<= 512 chars).
  static String buildExtractionPrompt(ParsedDataFile file) {
    return '''
Task: Extract ONLY explicit entities, relationships, and facts directly stated in the Text.
Do NOT guess, invent, or include pronouns (he, she, it, they) or generic words.
Keep entity names short (1-4 words). Keep predicates short (1-3 words, e.g. "works on", "reports to", "deadline is", "nickname of").
IMPORTANT: If a message header/sender uses a nickname or saved contact name and the message/reply addresses or mentions a real name (e.g., sender "Chintu" and reply says "Hi Rahul"), link them with: {"subject": "Chintu", "predicate": "nickname of", "object": "Rahul"}.
Output ONLY valid JSON matching this schema:

Example:
Text: "Alice works on Project Sky. Project Sky launches on 10 May 2027."
JSON:
{
  "entities": [
    {"name": "Alice", "type": "person"},
    {"name": "Project Sky", "type": "project"},
    {"name": "10 May 2027", "type": "date"}
  ],
  "relationships": [
    {"subject": "Alice", "predicate": "works on", "object": "Project Sky"},
    {"subject": "Project Sky", "predicate": "launches on", "object": "10 May 2027"}
  ],
  "facts": [
    {"entity": "Alice", "attribute": "project", "value": "Project Sky", "statement": "Alice works on Project Sky."},
    {"entity": "Project Sky", "attribute": "launch date", "value": "10 May 2027", "statement": "Project Sky launches on 10 May 2027."}
  ]
}

Now extract from:
Text: "${file.body.replaceAll('"', "'")}"
JSON:
''';
  }

  /// Parses and validates raw LLM output into [ExtractedKnowledge].
  /// Throws [FormatException] if no valid JSON object or no valid knowledge
  /// items could be extracted.
  static ExtractedKnowledge parseAndValidate(String rawResponse) {
    final jsonText = _extractJsonObject(rawResponse);
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonText);
    } on FormatException catch (e) {
      throw FormatException('LLM returned invalid JSON: ${e.message}');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Expected a JSON object from LLM.');
    }

    final entities = <ExtractedEntity>[];
    final seenEntities = <String>{};
    final rawEntities = decoded['entities'];
    if (rawEntities is List) {
      for (final item in rawEntities) {
        if (item is Map) {
          final name = (item['name'] ?? '').toString().trim();
          final type = (item['type'] ?? 'concept').toString().trim();
          final lower = name.toLowerCase();
          if (name.length >= 2 &&
              name.split(RegExp(r'\s+')).length <= 6 &&
              !_ignoredEntityNames.contains(lower) &&
              seenEntities.add(lower)) {
            entities.add(
              ExtractedEntity(
                name: name,
                type: type.isEmpty ? 'concept' : type.toLowerCase(),
              ),
            );
          }
        }
      }
    }

    final relationships = <ExtractedRelationship>[];
    final seenRels = <String>{};
    final rawRels = decoded['relationships'];
    if (rawRels is List) {
      for (final item in rawRels) {
        if (item is Map) {
          final subject = (item['subject'] ?? '').toString().trim();
          final predicate = (item['predicate'] ?? '').toString().trim();
          final object = (item['object'] ?? '').toString().trim();
          final sLow = subject.toLowerCase();
          final oLow = object.toLowerCase();
          final pLow = predicate.toLowerCase();
          if (subject.length >= 2 &&
              object.length >= 2 &&
              predicate.isNotEmpty &&
              sLow != oLow &&
              !_ignoredEntityNames.contains(sLow) &&
              !_ignoredEntityNames.contains(oLow) &&
              seenRels.add('$sLow|$pLow|$oLow')) {
            relationships.add(
              ExtractedRelationship(
                subject: subject,
                predicate: predicate,
                object: object,
              ),
            );
          }
        }
      }
    }

    final facts = <ExtractedFact>[];
    final rawFacts = decoded['facts'];
    if (rawFacts is List) {
      for (final item in rawFacts) {
        if (item is Map) {
          final entity = (item['entity'] ?? '').toString().trim();
          final attribute = (item['attribute'] ?? '').toString().trim();
          final value = (item['value'] ?? '').toString().trim();
          var statement = (item['statement'] ?? '').toString().trim();
          if (statement.isEmpty &&
              entity.isNotEmpty &&
              attribute.isNotEmpty &&
              value.isNotEmpty) {
            statement = '$entity $attribute is $value.';
          }
          if (entity.isNotEmpty && statement.isNotEmpty) {
            facts.add(
              ExtractedFact(
                entity: entity,
                attribute: attribute.isEmpty ? 'info' : attribute,
                value: value.isEmpty ? statement : value,
                statement: statement,
              ),
            );
          }
        }
      }
    }

    final result = ExtractedKnowledge(
      entities: entities,
      relationships: relationships,
      facts: facts,
    );

    if (result.isEmpty) {
      throw const FormatException(
        'Validated output contained no entities, relationships, or facts.',
      );
    }

    return result;
  }

  /// Deterministic rule/code-based extractor that pre-generates entities,
  /// relationships, and facts directly from [text] without calling an LLM.
  /// Used to pre-populate the Manual KG review dialog so the user can edit,
  /// remove, or add items before saving.
  static ExtractedKnowledge extractWithRules(String text) {
    final entities = <ExtractedEntity>[];
    final seenEntities = <String>{};

    void addEntity(String rawName, String type) {
      final name = rawName
          .trim()
          .replaceAll(RegExp(r'''^["'\(\[]+|["'\)\],.:;!?]+$'''), '')
          .trim();
      final lower = name.toLowerCase();
      if (name.length < 2 ||
          name.length > 48 ||
          name.split(RegExp(r'\s+')).length > 5 ||
          _ignoredEntityNames.contains(lower)) {
        return;
      }
      if (seenEntities.add(lower)) {
        entities.add(ExtractedEntity(name: name, type: type));
      }
    }

    // 1. Dates
    final dateRe = RegExp(
      r'\b(\d{1,2}\s+(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Sept|Oct|Nov|Dec)[a-z]*\.?(?:\s+\d{4})?|\d{4}-\d{2}-\d{2}|\d{1,2}/\d{1,2}/\d{2,4})\b',
      caseSensitive: false,
    );
    for (final m in dateRe.allMatches(text)) {
      addEntity(m.group(0)!, 'date');
    }

    // 2. Currency / amounts
    final moneyRe = RegExp(
      r'(?:Rs\.?|INR|USD|\$|€|£)\s?\d[\d,]*(?:\.\d+)?',
      caseSensitive: false,
    );
    for (final m in moneyRe.allMatches(text)) {
      addEntity(m.group(0)!, 'money');
    }

    // 3. Proper noun phrases (1-3 capitalized words)
    final orgHints = RegExp(
      r'\b(Inc|Ltd|LLC|Corp|Company|University|College|School|Bank|Hospital|Institute|Technologies|Systems|Labs|Group)\b',
      caseSensitive: false,
    );
    final projHints = RegExp(r'\b(Project|App|Platform|System|Model)\b');
    final propRe = RegExp(r'\b([A-Z][a-zA-Z0-9]+(?:\s+[A-Z][a-zA-Z0-9]+){0,2})\b');
    const stopStarts = {
      'The', 'This', 'That', 'These', 'Those', 'When', 'Where', 'What',
      'Who', 'Why', 'How', 'And', 'But', 'For', 'With', 'From', 'Into',
      'After', 'Before', 'About', 'Also', 'Very', 'Some', 'Many', 'All',
      'Yes', 'No', 'Not', 'Please', 'Hello', 'Hey', 'Hi', 'Note', 'Task',
      'Event', 'Source', 'Message', 'Sender', 'Subject', 'Today', 'Tomorrow',
    };
    for (final m in propRe.allMatches(text)) {
      final phrase = m.group(1)!.trim();
      final firstWord = phrase.split(RegExp(r'\s+')).first;
      if (stopStarts.contains(firstWord) && !phrase.contains(' ')) continue;
      final type = orgHints.hasMatch(phrase)
          ? 'organization'
          : projHints.hasMatch(phrase)
          ? 'project'
          : 'concept';
      addEntity(phrase, type);
    }

    // 4. Key-value lines like "Name: Rahul", "City: Hyderabad"
    final kvRe = RegExp(
      r'^([A-Za-z][A-Za-z\s]{1,22}):\s*([^\n]{2,48})$',
      multiLine: true,
    );
    final relationships = <ExtractedRelationship>[];
    final seenRels = <String>{};
    void addRel(String s, String p, String o) {
      final sub = s.trim();
      final pred = p.trim();
      final obj = o.trim();
      if (sub.length < 2 || obj.length < 2 || pred.isEmpty) return;
      if (sub.toLowerCase() == obj.toLowerCase()) return;
      if (_ignoredEntityNames.contains(sub.toLowerCase()) ||
          _ignoredEntityNames.contains(obj.toLowerCase())) {
        return;
      }
      final key = '${sub.toLowerCase()}|${pred.toLowerCase()}|${obj.toLowerCase()}';
      if (seenRels.add(key)) {
        relationships.add(
          ExtractedRelationship(subject: sub, predicate: pred, object: obj),
        );
      }
    }

    for (final m in kvRe.allMatches(text)) {
      final k = m.group(1)!.trim();
      final v = m.group(2)!.trim();
      if (k.toLowerCase() == 'source' ||
          k.toLowerCase() == 'event' ||
          k.toLowerCase() == 'timestamp') {
        continue;
      }
      addEntity(k, 'concept');
      addEntity(v, 'concept');
      addRel(k, 'is', v);
    }

    // 5. Simple verb-phrase triples within sentences
    const predicates = [
      'works on', 'works at', 'lives in', 'located in', 'belongs to',
      'reports to', 'created by', 'built by', 'managed by', 'owned by',
      'launched on', 'launches on', 'started on', 'deadline is', 'depends on',
      'part of', 'member of', 'friend of', 'married to', 'studied at',
      'uses', 'builds', 'creates', 'owns', 'leads', 'manages', 'knows',
      'likes', 'wants', 'needs', 'has', 'is',
    ];
    final sentences = text.split(RegExp(r'[\n.!?]+'));
    for (final rawSentence in sentences) {
      final sentence = rawSentence.trim();
      if (sentence.length < 6) continue;
      final lower = sentence.toLowerCase();

      var matchedVerb = false;
      for (final pred in predicates) {
        final idx = lower.indexOf(' $pred ');
        if (idx <= 1) continue;
        final left = sentence.substring(0, idx).trim();
        final right = sentence.substring(idx + pred.length + 2).trim();
        final leftParts = left.split(RegExp(r'\s+'));
        final rightParts = right.split(RegExp(r'\s+'));
        final subj = leftParts.length > 3
            ? leftParts.sublist(leftParts.length - 3).join(' ')
            : left;
        final obj = rightParts.length > 3
            ? rightParts.sublist(0, 3).join(' ')
            : right;
        if (subj.length >= 2 && obj.length >= 2) {
          addEntity(subj, 'concept');
          addEntity(obj, 'concept');
          addRel(subj, pred, obj);
          matchedVerb = true;
          break;
        }
      }

      // If no verb matched, link entities mentioned in the same sentence
      if (!matchedVerb) {
        final present = entities
            .where((e) => lower.contains(e.name.toLowerCase()))
            .toList();
        for (var i = 0; i + 1 < present.length && i < 4; i++) {
          addRel(present[i].name, 'related to', present[i + 1].name);
        }
      }
    }

    // 6. Generate concise facts from relationships
    final facts = <ExtractedFact>[
      for (final r in relationships)
        ExtractedFact(
          entity: r.subject,
          attribute: r.predicate,
          value: r.object,
          statement: '${r.subject} ${r.predicate} ${r.object}.',
        ),
    ];

    return ExtractedKnowledge(
      entities: entities,
      relationships: relationships,
      facts: facts,
    );
  }

  /// Strips markdown fences / escaped newlines and locates the outermost JSON
  /// object `{ ... }` in the LLM response.
  static String _extractJsonObject(String raw) {
    var cleaned = raw
        .replaceAll(r'\r\n', '\n')
        .replaceAll(r'\n', '\n')
        .replaceAll('\r\n', '\n')
        .trim();

    final fenceMatch = RegExp(
      r'```(?:json)?\s*([\s\S]*?)```',
      caseSensitive: false,
    ).firstMatch(cleaned);
    if (fenceMatch != null) {
      cleaned = (fenceMatch.group(1) ?? '').trim();
    }

    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    if (start == -1 || end == -1 || end <= start) {
      throw const FormatException('No JSON object found in LLM response.');
    }

    var jsonSlice = cleaned.substring(start, end + 1);
    // Remove common trailing commas emitted by small LLMs.
    jsonSlice = jsonSlice.replaceAllMapped(
      RegExp(r',\s*([}\]])'),
      (match) => match.group(1)!,
    );
    return jsonSlice;
  }
}
