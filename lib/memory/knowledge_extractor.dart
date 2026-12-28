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
