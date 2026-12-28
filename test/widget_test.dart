import 'package:agent_local/main.dart';
import 'package:agent_local/widgets/markdown_response_view.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('AgentLocalApp renders title and prompt input', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const AgentLocalApp());

    expect(find.text('Agent Local'), findsOneWidget);
    expect(find.text('Ask something...'), findsOneWidget);
  });

  testWidgets('MarkdownResponseView converts literal \\n and renders Mermaid', (
    WidgetTester tester,
  ) async {
    const raw =
        r'## Overview\n\n- **Step 1**: First item\n- **Step 2**: Second item\n\n'
        r'```mermaid\nflowchart TD\nA[Start] --> B[End]\n```';

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: MarkdownResponseView(text: raw)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining(r'\n'), findsNothing);
    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Diagram (Mermaid)'), findsOneWidget);
  });
}
