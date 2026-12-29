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
Do NOT guess, invent, or include generic words.
Keep entity names short (1-4 words). Keep predicates short (1-3 words, e.g. "works on", "reports to", "deadline is", "studied at", "mother of", "nickname of").
IMPORTANT OWNER / RECIPIENT RULE:
- Incoming messages, emails, and notifications are addressed TO the device owner ("Me").
- If a message/email comes from a sender (e.g. "Mom", "Dad", "Alice") and says "you", "your", or "son"/"daughter" to the recipient, represent the recipient as "Me" (or their real name if explicitly stated in the text) so everything stays connected in one graph.
- Example: If Mom texts "Hey son you studied in Osmania University", extract:
  {"subject": "Mom", "predicate": "mother of", "object": "Me"},
  {"subject": "Me", "predicate": "studied at", "object": "Osmania University"}.
- If a message header/sender uses a nickname or saved contact name and the message/reply addresses or mentions a real name (e.g., sender "Chintu" and reply says "Hi Rahul"), link them with: {"subject": "Chintu", "predicate": "nickname of", "object": "Rahul"}.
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
Sender/Source: "${file.source.replaceAll('"', "'")}"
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
  static ExtractedKnowledge extractWithRules(String text, {String? source}) {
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

    // 4. Key-value lines like "From: Rahul", "Subject: Birthday Invitation", "City: Hyderabad"
    final kvRe = RegExp(
      r'^([A-Za-z][A-Za-z\s]{1,22}):\s*([^\n]{2,64})$',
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

    String? detectedSender;
    String? detectedEvent;
    final eventHintRe = RegExp(
      r'\b(birthday|invitation|invite|party|meeting|wedding|event|anniversary|dinner|lunch)\b',
      caseSensitive: false,
    );
    final genericSources = {
      'manual input', 'manual kg', 'gmail', 'email', 'whatsapp', 'sms',
      'instagram', 'notification', 'unknown', 'app',
    };

    if (source != null) {
      final cleanSrc = source.trim();
      if (cleanSrc.length >= 2 &&
          !genericSources.contains(cleanSrc.toLowerCase())) {
        detectedSender = cleanSrc;
        addEntity(cleanSrc, 'person');
        addEntity('Me', 'person');
        addRel(cleanSrc, 'messaged', 'Me');
      }
    }

    for (final m in kvRe.allMatches(text)) {
      final k = m.group(1)!.trim();
      final v = m.group(2)!.trim();
      final kLow = k.toLowerCase();
      if (kLow == 'source' || kLow == 'event' || kLow == 'timestamp') {
        continue;
      }
      if (kLow == 'from' || kLow == 'sender') {
        detectedSender = v;
        addEntity(v, 'person');
        addEntity('Me', 'person');
        addRel(v, 'sent email to', 'Me');
        continue;
      }
      if (kLow == 'subject' || kLow == 'title') {
        if (eventHintRe.hasMatch(v)) {
          detectedEvent = v;
          addEntity(v, 'event');
          addEntity('Me', 'person');
          if (detectedSender != null) {
            addRel(detectedSender, 'invited Me to', v);
          } else {
            addRel('Me', 'invited to', v);
          }
        } else {
          addEntity(v, 'topic');
        }
        continue;
      }
      addEntity(k, 'concept');
      addEntity(v, 'concept');
      addRel(k, 'is', v);
    }

    // Link detected dates to detected birthday/invitation event.
    if (detectedEvent == null &&
        RegExp(r'\bbirthday\b', caseSensitive: false).hasMatch(text)) {
      detectedEvent = 'Birthday Invitation';
      addEntity(detectedEvent, 'event');
      if (detectedSender != null) {
        addRel(detectedSender, 'invited Me to', detectedEvent);
      }
    }
    if (detectedEvent != null) {
      for (final e in entities.where((e) => e.type == 'date').toList()) {
        addRel(detectedEvent, 'on date', e.name);
      }
    }

    // 5. Simple verb-phrase triples within sentences
    const predicates = [
      'works on', 'works at', 'worked at', 'lives in', 'lived in',
      'located in', 'belongs to', 'reports to', 'created by', 'built by',
      'managed by', 'owned by', 'launched on', 'launches on', 'started on',
      'deadline is', 'depends on', 'graduated from', 'studied at', 'studied in',
      'went to', 'visited', 'been to', 'bought', 'part of', 'member of',
      'friend of', 'married to', 'uses', 'builds', 'creates', 'owns', 'leads',
      'manages', 'knows', 'likes', 'wants', 'needs', 'has', 'is',
    ];
    const ownerPronouns = {'you', 'your', 'yourself', 'i', 'me', 'my', 'son', 'daughter'};
    String normalizeSubject(String raw) {
      final clean = raw.trim().replaceAll(RegExp(r'''^["'\(\[]+|["'\)\],.:;!?]+$'''), '').trim();
      final lower = clean.toLowerCase();
      if (ownerPronouns.contains(lower)) return 'Me';
      return clean;
    }

    // Split on punctuation as well as common conversational connectors.
    final clauses = text.split(RegExp(r'[\n.!?]+|\b(?:right|and then|also|on that|that day)\b', caseSensitive: false));
    for (final rawClause in clauses) {
      final clause = rawClause.trim();
      if (clause.length < 6) continue;
      final lower = clause.toLowerCase();

      // Detect family sender/mentions to link to Me.
      if (RegExp(r'\b(mom|mother|amma)\b', caseSensitive: false).hasMatch(clause)) {
        addEntity('Mom', 'person');
        addEntity('Me', 'person');
        addRel('Mom', 'mother of', 'Me');
      } else if (RegExp(r'\b(dad|father|nanna|papa)\b', caseSensitive: false).hasMatch(clause)) {
        addEntity('Dad', 'person');
        addEntity('Me', 'person');
        addRel('Dad', 'father of', 'Me');
      }

      var matchedVerb = false;
      for (final pred in predicates) {
        final idx = lower.indexOf(' $pred ');
        if (idx <= 0) continue;
        final left = clause.substring(0, idx).trim();
        final right = clause.substring(idx + pred.length + 2).trim();
        final leftParts = left.split(RegExp(r'\s+'));
        final rightParts = right.split(RegExp(r'\s+'));
        final rawSubj = leftParts.last;
        final subj = normalizeSubject(
          ownerPronouns.contains(rawSubj.toLowerCase())
              ? rawSubj
              : (leftParts.length > 3
                    ? leftParts.sublist(leftParts.length - 3).join(' ')
                    : left),
        );
        // Stop object at next question/connector word if present.
        final stopObj = {'have', 'has', 'did', 'do', 'does', 'you', 'right', 'and', 'but', 'so', 'then'};
        final objWords = <String>[];
        for (final w in rightParts) {
          if (objWords.isNotEmpty && stopObj.contains(w.toLowerCase())) break;
          objWords.add(w);
          if (objWords.length >= 4) break;
        }
        final obj = objWords.join(' ').trim();
        if (subj.length >= 2 && obj.length >= 2) {
          addEntity(subj, subj == 'Me' ? 'person' : 'concept');
          addEntity(obj, 'concept');
          addRel(subj, pred, obj);
          matchedVerb = true;
          break;
        }
      }

      // If no verb matched, link entities mentioned in the same clause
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
