// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:mermaid_flutter/mermaid_flutter.dart';

/// Renders LLM responses as rich offline Markdown (headings, bold, italic,
/// lists, tables, blockquotes, code blocks) and natively renders fenced
/// ```mermaid ... ``` diagrams using `mermaid_flutter` (no WebView/internet).
class MarkdownResponseView extends StatelessWidget {
  const MarkdownResponseView({
    super.key,
    required this.text,
    this.isStreaming = false,
  });

  final String text;
  final bool isStreaming;

  static final RegExp _mermaidFencePattern = RegExp(
    r'```mermaid\s*([\s\S]*?)```',
    caseSensitive: false,
  );

  static final RegExp _incompleteMermaidPattern = RegExp(
    r'```mermaid\s*([\s\S]*)$',
    caseSensitive: false,
  );

  static final RegExp _escapedNewlinePattern = RegExp(r'\\r\\n|\\n|\\r');

  /// Gemma / MediaPipe can emit literal `\n` (two chars: backslash + `n`)
  /// instead of actual newline characters, which breaks headings, lists, and
  /// fenced ```mermaid blocks. Convert them to real newlines outside ordinary
  /// non-mermaid code blocks.
  static String _normalizeText(String input) {
    var normalized = input.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    // Handle double-escaped sequences like `\\n` first.
    normalized = normalized.replaceAll(r'\\r\\n', '\n');
    normalized = normalized.replaceAll(r'\\n', '\n');
    normalized = normalized.replaceAll(r'\\r', '\n');
    // Convert literal `\n`, `\r\n`, `\r` into actual newlines.
    normalized = normalized.replaceAll(_escapedNewlinePattern, '\n');
    // Also convert literal `\t` into spaces so indentation renders cleanly.
    normalized = normalized.replaceAll(r'\t', '  ');
    return normalized;
  }

  List<_ResponseSegment> _parseSegments(String input) {
    final normalized = _normalizeText(input);
    final segments = <_ResponseSegment>[];
    var cursor = 0;

    for (final match in _mermaidFencePattern.allMatches(normalized)) {
      if (match.start > cursor) {
        final before = normalized.substring(cursor, match.start).trim();
        if (before.isNotEmpty) {
          segments.add(_ResponseSegment.markdown(before));
        }
      }
      final diagramSource = (match.group(1) ?? '').trim();
      if (diagramSource.isNotEmpty) {
        segments.add(_ResponseSegment.mermaid(diagramSource));
      }
      cursor = match.end;
    }

    final remaining = normalized.substring(cursor);
    if (remaining.isNotEmpty) {
      final incompleteMatch = _incompleteMermaidPattern.firstMatch(remaining);
      if (incompleteMatch != null && isStreaming) {
        final before = remaining.substring(0, incompleteMatch.start).trim();
        if (before.isNotEmpty) {
          segments.add(_ResponseSegment.markdown(before));
        }
        final partialSource = (incompleteMatch.group(1) ?? '').trim();
        segments.add(_ResponseSegment.pendingMermaid(partialSource));
      } else {
        final trimmed = remaining.trim();
        if (trimmed.isNotEmpty) {
          segments.add(_ResponseSegment.markdown(trimmed));
        }
      }
    }

    return segments;
  }

  @override
  Widget build(BuildContext context) {
    final segments = _parseSegments(text);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final styleSheet = MarkdownStyleSheet(
      p: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
      h1: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
      h2: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
      h3: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
      h4: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
      strong: const TextStyle(fontWeight: FontWeight.bold),
      em: const TextStyle(fontStyle: FontStyle.italic),
      listBullet: theme.textTheme.bodyMedium,
      code: theme.textTheme.bodySmall?.copyWith(
        fontFamily: 'monospace',
        backgroundColor: colorScheme.surfaceContainerLow,
      ),
      codeblockPadding: const EdgeInsets.all(12),
      codeblockDecoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      blockquotePadding: const EdgeInsets.all(12),
      blockquoteDecoration: BoxDecoration(
        border: Border(left: BorderSide(color: colorScheme.primary, width: 3)),
        color: colorScheme.surfaceContainerLow,
      ),
      tableBorder: TableBorder.all(color: colorScheme.outlineVariant, width: 1),
      tableCellsPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < segments.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          switch (segments[i].kind) {
            _SegmentKind.markdown => MarkdownBody(
              data: segments[i].content,
              selectable: true,
              softLineBreak: true,
              extensionSet: md.ExtensionSet.gitHubFlavored,
              styleSheet: styleSheet,
            ),
            _SegmentKind.mermaid => _MermaidCard(source: segments[i].content),
            _SegmentKind.pendingMermaid => _PendingMermaidCard(
              source: segments[i].content,
            ),
          },
        ],
      ],
    );
  }
}

enum _SegmentKind { markdown, mermaid, pendingMermaid }

class _ResponseSegment {
  const _ResponseSegment._(this.kind, this.content);

  factory _ResponseSegment.markdown(String content) =>
      _ResponseSegment._(_SegmentKind.markdown, content);

  factory _ResponseSegment.mermaid(String content) =>
      _ResponseSegment._(_SegmentKind.mermaid, content);

  factory _ResponseSegment.pendingMermaid(String content) =>
      _ResponseSegment._(_SegmentKind.pendingMermaid, content);

  final _SegmentKind kind;
  final String content;
}

class _MermaidCard extends StatelessWidget {
  const _MermaidCard({required this.source});

  final String source;

  void _openFullscreen(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => _MermaidFullscreenScreen(source: source),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            color: colorScheme.surfaceContainerLow,
            child: Row(
              children: [
                Icon(
                  Icons.account_tree_outlined,
                  size: 16,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Diagram (Mermaid)',
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => _openFullscreen(context),
                  tooltip: 'Expand diagram',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: Icon(
                    Icons.open_in_full,
                    size: 16,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 280,
            child: MermaidView(
              source: source,
              onRequestFullscreen: () => _openFullscreen(context),
              errorBuilder: (context, error) => SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Could not render diagram — showing source:',
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SelectableText(
                      source,
                      style: textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MermaidFullscreenScreen extends StatelessWidget {
  const _MermaidFullscreenScreen({required this.source});

  final String source;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mermaid Diagram'),
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          tooltip: 'Close',
          icon: const Icon(Icons.close),
        ),
      ),
      body: SafeArea(
        child: MermaidView(
          source: source,
          allowFullscreen: false,
          backgroundColor: colorScheme.surface,
          errorBuilder: (context, error) => Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Could not render diagram — showing source:',
                    style: textTheme.labelMedium?.copyWith(
                      color: colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    source,
                    style: textTheme.bodyMedium?.copyWith(
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PendingMermaidCard extends StatelessWidget {
  const _PendingMermaidCard({required this.source});

  final String source;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 8),
              Text('Building Mermaid diagram...', style: textTheme.labelSmall),
            ],
          ),
          if (source.isNotEmpty) ...[
            const SizedBox(height: 8),
            SelectableText(
              source,
              style: textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
            ),
          ],
        ],
      ),
    );
  }
}
