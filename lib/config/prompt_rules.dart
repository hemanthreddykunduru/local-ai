/// Editable prompt-enhancement checklist.
///
/// To add, remove, or customize rules in the future, simply edit
/// [buildDefaultPromptRules] below. Each rule can also be checked/unchecked
/// inside the app from the checklist icon in the top bar.
class PromptRule {
  PromptRule({
    required this.id,
    required this.title,
    required this.description,
    required this.instruction,
    this.triggerKeywords = const [],
    this.enabled = false,
  });

  final String id;
  final String title;
  final String description;

  /// If non-empty, this rule only triggers when the user's prompt contains
  /// at least one of these words/phrases (case-insensitive).
  /// If empty, the rule applies to every prompt when checked.
  final List<String> triggerKeywords;

  /// Instruction appended to the prompt before sending it to the LLM.
  final String instruction;

  bool enabled;

  bool matches(String prompt) {
    if (!enabled) return false;
    if (triggerKeywords.isEmpty) return true;
    final lower = prompt.toLowerCase();
    return triggerKeywords.any((keyword) => lower.contains(keyword.toLowerCase()));
  }
}

/// Default editable list of prompt rules.
///
/// Add new `PromptRule(...)` items here whenever you want more presets.
List<PromptRule> buildDefaultPromptRules() => [
  PromptRule(
    id: 'mermaid_diagram',
    title: 'Diagram / graph → Mermaid',
    description:
        'When your prompt mentions a diagram, graph, flowchart, chart, etc., '
        'tells the model to respond with a ```mermaid code block.',
    triggerKeywords: const [
      'diagram',
      'graph',
      'flowchart',
      'flow chart',
      'chart',
      'architecture',
      'workflow',
      'sequence',
      'mindmap',
      'mind map',
      'state machine',
      'er diagram',
      'class diagram',
      'visual',
      'plot',
    ],
    instruction:
        'Generate a valid Mermaid diagram inside a ```mermaid code block '
        '(for example `flowchart TD`, `sequenceDiagram`, `classDiagram`, or `pie`). '
        'Put each diagram statement on its own line using real line breaks, '
        'keep labels short, and avoid special characters inside node brackets.',
    enabled: true,
  ),
  PromptRule(
    id: 'markdown_format',
    title: 'Clean Markdown formatting',
    description:
        'Encourages clear headings, bullet points, and bold key terms for '
        'detailed questions (skipped for casual chat like "Hi").',
    triggerKeywords: const [
      'explain',
      'describe',
      'difference',
      'compare',
      'list',
      'steps',
      'guide',
      'tutorial',
      'how to',
      'how does',
      'summary',
      'summarize',
      'details',
      'overview',
      'benefits',
      'pros and cons',
      'features',
      'architecture',
    ],
    instruction:
        'Format the response cleanly in Markdown using headings, bullet points, '
        'and bold text for key terms.',
    enabled: true,
  ),
  PromptRule(
    id: 'concise_answer',
    title: 'Concise & direct',
    description: 'Keeps answers short and straight to the point.',
    instruction: 'Be concise and straight to the point.',
    enabled: false,
  ),
  PromptRule(
    id: 'step_by_step',
    title: 'Step-by-step guide',
    description: 'Asks for numbered step-by-step instructions.',
    instruction: 'Explain step by step using a numbered list.',
    enabled: false,
  ),
  PromptRule(
    id: 'code_examples',
    title: 'Include code examples',
    description: 'Asks for short code examples when helpful.',
    instruction: 'Include a short fenced code example if relevant.',
    enabled: false,
  ),
];

/// Applies all enabled and matching [rules] to [userPrompt] before sending
/// it to the LLM.
String applyPromptRules(String userPrompt, List<PromptRule> rules) {
  final matchedInstructions = rules
      .where((rule) => rule.matches(userPrompt))
      .map((rule) => rule.instruction.trim())
      .where((text) => text.isNotEmpty)
      .toList();

  if (matchedInstructions.isEmpty) {
    return userPrompt;
  }

  final buffer = StringBuffer(userPrompt.trim())
    ..writeln()
    ..writeln()
    ..writeln('Instructions:');
  for (final instruction in matchedInstructions) {
    buffer.writeln('- $instruction');
  }
  return buffer.toString();
}
