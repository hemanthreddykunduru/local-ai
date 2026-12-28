import 'dart:convert';
import 'dart:math';

import 'models.dart';

/// Pure-Dart, 100% offline text chunker and vector embedder.
///
/// Uses a deterministic signed-feature-hashing projection (256 dimensions,
/// L2-normalized) so documents can be embedded and searched with cosine
/// similarity instantly on any device without downloading another model.
class LocalEmbedder {
  const LocalEmbedder._();

  static const int dimensions = 256;

  static const Set<String> _stopWords = {
    'a',
    'an',
    'and',
    'are',
    'as',
    'at',
    'be',
    'by',
    'for',
    'from',
    'has',
    'have',
    'in',
    'is',
    'it',
    'of',
    'on',
    'or',
    'that',
    'the',
    'this',
    'to',
    'was',
    'were',
    'with',
  };

  /// Splits text into clean overlapping chunks suited for embedding storage.
  static List<String> chunkText(
    String text, {
    int maxChars = 420,
    int overlapChars = 60,
  }) {
    final normalized = text
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .trim();
    if (normalized.isEmpty) return const [];

    final paragraphs = normalized
        .split(RegExp(r'\n{2,}'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    final chunks = <String>[];
    final current = StringBuffer();

    for (final para in paragraphs) {
      if (current.isEmpty) {
        if (para.length <= maxChars) {
          current.write(para);
        } else {
          chunks.addAll(_sliceLongText(para, maxChars, overlapChars));
        }
      } else if (current.length + 1 + para.length <= maxChars) {
        current
          ..write('\n')
          ..write(para);
      } else {
        chunks.add(current.toString().trim());
        current.clear();
        if (para.length <= maxChars) {
          current.write(para);
        } else {
          chunks.addAll(_sliceLongText(para, maxChars, overlapChars));
        }
      }
    }

    if (current.isNotEmpty) {
      chunks.add(current.toString().trim());
    }

    return chunks;
  }

  static List<String> _sliceLongText(
    String text,
    int maxChars,
    int overlapChars,
  ) {
    final out = <String>[];
    var start = 0;
    while (start < text.length) {
      var end = min(start + maxChars, text.length);
      if (end < text.length) {
        final space = text.lastIndexOf(' ', end);
        if (space > start + maxChars ~/ 2) {
          end = space;
        }
      }
      final slice = text.substring(start, end).trim();
      if (slice.isNotEmpty) out.add(slice);
      if (end >= text.length) break;
      start = max(0, end - overlapChars);
    }
    return out;
  }

  /// Generates a normalized 256-dimensional vector from [text].
  static List<double> embed(String text) {
    final vector = List<double>.filled(dimensions, 0.0);
    final tokens = _tokenize(text);
    if (tokens.isEmpty) return vector;

    for (var i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      _accumulate(vector, token, 1.0);
      // Add character trigrams for partial/morphological matching.
      if (token.length >= 4) {
        for (var j = 0; j <= token.length - 3; j++) {
          _accumulate(vector, token.substring(j, j + 3), 0.35);
        }
      }
      // Add bigram context for short phrases like "project alpha".
      if (i + 1 < tokens.length) {
        _accumulate(vector, '${token}_${tokens[i + 1]}', 0.65);
      }
    }

    var normSq = 0.0;
    for (final v in vector) {
      normSq += v * v;
    }
    if (normSq > 0) {
      final invNorm = 1.0 / sqrt(normSq);
      for (var i = 0; i < vector.length; i++) {
        vector[i] *= invNorm;
      }
    }

    return vector;
  }

  static void _accumulate(List<double> vector, String feature, double weight) {
    final hash = _fnv1a(feature);
    final index = hash % dimensions;
    final sign = ((hash >> 8) & 1) == 0 ? 1.0 : -1.0;
    vector[index] += sign * weight;
  }

  static int _fnv1a(String input) {
    var hash = 0x811c9dc5;
    for (final codeUnit in input.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  static List<String> _tokenize(String text) {
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length > 1 && !_stopWords.contains(w))
        .toList();
  }

  static double cosineSimilarity(List<double> a, List<double> b) {
    if (a.length != b.length || a.isEmpty) return 0.0;
    var dot = 0.0;
    var normA = 0.0;
    var normB = 0.0;
    for (var i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
      normA += a[i] * a[i];
      normB += b[i] * b[i];
    }
    if (normA == 0 || normB == 0) return 0.0;
    return dot / (sqrt(normA) * sqrt(normB));
  }

  static String encodeVector(List<double> vector) {
    return jsonEncode(
      vector.map((v) => double.parse(v.toStringAsFixed(5))).toList(),
    );
  }

  static List<double> decodeVector(String json) {
    final decoded = jsonDecode(json);
    if (decoded is! List) return const [];
    return decoded.map((e) => (e as num).toDouble()).toList();
  }

  /// Ranks stored [embeddings] by cosine similarity against [query].
  static List<EmbeddingChunkMatch> search({
    required String query,
    required List<MemoryEmbedding> embeddings,
    int topK = 5,
    double minScore = 0.16,
  }) {
    if (embeddings.isEmpty) return const [];
    final queryVec = embed(query);
    final matches = <EmbeddingChunkMatch>[];

    for (final item in embeddings) {
      final score = cosineSimilarity(queryVec, decodeVector(item.vectorJson));
      if (score >= minScore) {
        matches.add(EmbeddingChunkMatch(embedding: item, score: score));
      }
    }

    matches.sort((a, b) => b.score.compareTo(a.score));
    return matches.take(topK).toList();
  }
}
