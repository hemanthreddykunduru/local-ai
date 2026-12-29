import 'dart:async';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_mediapipe/flutter_edge_ai_mediapipe.dart';

import 'config/prompt_rules.dart';
import 'memory/encryption_service.dart';
import 'memory/kg_service.dart';
import 'memory/memory_database.dart';
import 'memory/models.dart';
import 'memory/notification_service.dart';
import 'memory/storage_manager.dart';
import 'memory/background_process_controller.dart';
import 'widgets/process_ring_icon.dart';
import 'widgets/knowledge_graph_screen.dart';
import 'widgets/markdown_response_view.dart';
import 'widgets/system_usage_gauge.dart';

const String kModelFilename = 'Gemma3-1B-IT_multi-prefill-seq_q8_ekv2048.task';
const String kModelAssetPath = 'assets/models/$kModelFilename';

bool get _isDesktop {
  if (kIsWeb) return false;
  return defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.macOS;
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AgentLocalApp());
}

class AgentLocalApp extends StatelessWidget {
  const AgentLocalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Agent Local',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const LocalPromptScreen(),
    );
  }
}

class LocalPromptScreen extends StatefulWidget {
  const LocalPromptScreen({super.key});

  @override
  State<LocalPromptScreen> createState() => _LocalPromptScreenState();
}

class _LocalPromptScreenState extends State<LocalPromptScreen> {
  final TextEditingController _promptController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<PromptRule> _promptRules = buildDefaultPromptRules();

  InferenceModel? _model;
  InferenceChat? _chat;
  StreamSubscription<ModelResponse>? _responseSub;

  MemoryDatabase? _memoryDatabase;
  KgService? _kgService;
  NotificationCaptureService? _notificationService;

  bool _isInitializing = true;
  bool _isGenerating = false;
  bool _isProcessingData = false;
  int? _installProgress;
  String _statusMessage = 'Initializing local model...';
  String? _errorMessage;

  String _lastPrompt = '';
  String _response = '';

  @override
  void initState() {
    super.initState();
    _initMemoryAndModel();
  }

  Future<void> _initMemoryAndModel() async {
    await _initMemory();
    await _initModel();
  }

  Future<void> _initMemory() async {
    if (kIsWeb) return;
    try {
      final encryption = EncryptionService();
      final storage = MemoryStorageManager(encryptionService: encryption);
      await storage.initialize(seedSampleFiles: false);

      final db = MemoryDatabase(
        dbPath: storage.databasePath,
        encryptionService: encryption,
      );
      await db.initialize();

      final kgService = KgService(storageManager: storage, database: db);
      final notificationService = NotificationCaptureService(
        storageManager: storage,
      );

      // Pull any non-promotional notifications captured while the app was closed.
      await notificationService.syncCapturedNotifications();

      if (!mounted) return;
      setState(() {
        _memoryDatabase = db;
        _kgService = kgService;
        _notificationService = notificationService;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to initialize encrypted memory:\n$e';
      });
    }
  }

  Future<void> _initModel() async {
    if (_isDesktop) {
      setState(() {
        _isInitializing = false;
        _errorMessage =
            'MediaPipe .task models are supported on Android, iOS, and Web.\n\n'
            'On Windows, Linux, and macOS desktop, MediaPipe LLM Inference has no '
            'native runtime. Switch to a .litertlm model with '
            'flutter_edge_ai_litertlm to run offline on desktop.';
      });
      return;
    }

    setState(() {
      _isInitializing = true;
      _errorMessage = null;
      _installProgress = null;
      _statusMessage = 'Initializing MediaPipe engine...';
    });

    try {
      await FlutterEdgeAi.initialize(inferenceEngines: [MediaPipeEngine()]);

      final alreadyInstalled = await FlutterEdgeAi.isModelInstalled(
        kModelFilename,
      );

      if (!alreadyInstalled) {
        if (!mounted) return;
        setState(() {
          _statusMessage =
              'First-time setup: copying model to device storage (one-time)...';
        });

        await FlutterEdgeAi.installModel(
          modelType: ModelType.gemmaIt,
          fileType: ModelFileType.task,
        ).fromAsset(kModelAssetPath).withProgress((progress) {
          if (!mounted) return;
          setState(() {
            _installProgress = progress;
          });
        }).install();
      }

      if (!mounted) return;
      setState(() {
        _installProgress = null;
        _statusMessage = 'Loading model into memory...';
      });

      final preferredBackend = kIsWeb ? null : PreferredBackend.cpu;
      final model = await FlutterEdgeAi.getActiveModel(
        maxTokens: 2048,
        preferredBackend: preferredBackend,
      );

      final chat = await model.openChat();

      if (!mounted) {
        await chat.close();
        await model.close();
        return;
      }

      setState(() {
        _model = model;
        _chat = chat;
        _isInitializing = false;
        _statusMessage = 'Ready (offline)';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _errorMessage = 'Failed to load model:\n$e';
      });
    }
  }

  /// Runs a single isolated extraction prompt on the existing LLM without
  /// polluting the user's chat session.
  Future<String> _runIsolatedExtraction(String prompt) async {
    final model = _model;
    if (model == null) {
      throw StateError('LLM model is not loaded yet.');
    }
    final tempChat = await model.openChat();
    try {
      await tempChat.addQueryChunk(Message.text(text: prompt, isUser: true));
      final buffer = StringBuffer();
      await for (final chunk in tempChat.generateChatResponseAsync()) {
        if (chunk is TextResponse) {
          buffer.write(chunk.token);
        }
      }
      return buffer.toString();
    } finally {
      await tempChat.close();
    }
  }

  /// Opens ONE LLM chat thread for all chunks belonging to a single file so
  /// context carries across chunks, then closes/resets the thread when done.
  Future<T> _runInFileSession<T>(
    Future<T> Function(Future<String> Function(String prompt) sendPrompt)
    action,
  ) async {
    final model = _model;
    if (model == null) {
      throw StateError('LLM model is not loaded yet.');
    }
    final fileChat = await model.openChat();
    try {
      Future<String> sendPrompt(String prompt) async {
        await fileChat.addQueryChunk(Message.text(text: prompt, isUser: true));
        final buffer = StringBuffer();
        await for (final chunk in fileChat.generateChatResponseAsync()) {
          if (chunk is TextResponse) {
            buffer.write(chunk.token);
          }
        }
        return buffer.toString();
      }

      return await action(sendPrompt);
    } finally {
      await fileChat.close();
    }
  }

  Future<ProcessReport?> _processPendingData() async {
    final kg = _kgService;
    if (kg == null || _model == null || _isProcessingData || _isGenerating) {
      return null;
    }

    setState(() {
      _isProcessingData = true;
      _statusMessage = 'Processing pending encrypted files...';
      _errorMessage = null;
    });

    try {
      final report = await kg.processPendingFiles(
        runLlm: _runIsolatedExtraction,
        runInFileSession: _runInFileSession,
        onStatus: (status) {
          if (!mounted) return;
          setState(() => _statusMessage = status);
        },
      );

      if (!mounted) return report;
      setState(() {
        _isProcessingData = false;
        _statusMessage = 'Ready (offline)';
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(report.toSummary())));
      return report;
    } catch (e) {
      if (!mounted) return null;
      setState(() {
        _isProcessingData = false;
        _statusMessage = 'Error';
        _errorMessage = 'Failed to process pending data:\n$e';
      });
      return null;
    }
  }

  Future<void> _openKnowledgeGraph() async {
    final kg = _kgService;
    if (kg == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => KnowledgeGraphScreen(
          kgService: kg,
          notificationService: _notificationService,
          onRunExtraction: _runIsolatedExtraction,
          onRunInFileSession: _runInFileSession,
          onProcessAllData: _processPendingData,
          canProcess: !_isInitializing && !_isGenerating && _model != null,
        ),
      ),
    );
  }

  Future<void> _generate() async {
    final prompt = _promptController.text.trim();
    final chat = _chat;
    if (prompt.isEmpty || chat == null || _isGenerating || _isProcessingData) {
      return;
    }

    _promptController.clear();
    FocusScope.of(context).unfocus();

    setState(() {
      _isGenerating = true;
      _errorMessage = null;
      _lastPrompt = prompt;
      _response = '';
      _statusMessage = 'Searching Knowledge Graph & Embeddings...';
    });

    try {
      GroundedPromptResult? grounded;
      if (_kgService != null) {
        grounded = await _kgService!.buildGroundedPrompt(prompt);
      }

      if (grounded != null && grounded.directFallbackAnswer != null) {
        if (!mounted) return;
        setState(() {
          _response = grounded!.directFallbackAnswer!;
          _isGenerating = false;
          _statusMessage = 'Ready (offline)';
        });
        return;
      }

      final promptToSend = (grounded != null && grounded.useKnowledgeGraph)
          ? grounded.promptForLlm
          : applyPromptRules(prompt, _promptRules);

      if (!mounted) return;
      setState(() {
        _statusMessage = (grounded != null && grounded.useKnowledgeGraph)
            ? 'Generating (from Memory)...'
            : 'Generating...';
      });

      // Use a fresh session for KG-grounded questions so previous turns never
      // contaminate factual retrieval.
      final activeChat = (grounded != null && grounded.useKnowledgeGraph)
          ? await _model!.openChat()
          : chat;
      final isTempChat = !identical(activeChat, chat);

      try {
        await activeChat.addQueryChunk(
          Message.text(text: promptToSend, isUser: true),
        );

        final buffer = StringBuffer();
        final completer = Completer<void>();

        _responseSub = activeChat.generateChatResponseAsync().listen(
          (chunk) {
            if (chunk is TextResponse) {
              buffer.write(chunk.token);
              if (!mounted) return;
              setState(() {
                _response = buffer.toString();
              });
              _scrollToBottom();
            }
          },
          onError: (Object error) {
            if (!completer.isCompleted) completer.completeError(error);
          },
          onDone: () {
            if (!completer.isCompleted) completer.complete();
          },
          cancelOnError: true,
        );

        await completer.future;
      } finally {
        if (isTempChat) {
          await activeChat.close();
        }
      }

      if (!mounted) return;
      setState(() {
        _isGenerating = false;
        _statusMessage = 'Ready (offline)';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isGenerating = false;
        _statusMessage = 'Error';
        _errorMessage = 'Generation failed:\n$e';
      });
    } finally {
      _responseSub = null;
    }
  }

  Future<void> _stopGeneration() async {
    await _chat?.stopGeneration();
    await _responseSub?.cancel();
    _responseSub = null;
    if (!mounted) return;
    setState(() {
      _isGenerating = false;
      _statusMessage = 'Stopped';
    });
  }

  Future<void> _resetChat() async {
    if (_isGenerating || _isProcessingData) return;
    final model = _model;
    if (model == null) return;

    setState(() {
      _lastPrompt = '';
      _response = '';
      _errorMessage = null;
      _promptController.clear();
    });

    try {
      await _chat?.close();
      final newChat = await model.openChat();
      if (!mounted) {
        await newChat.close();
        return;
      }
      setState(() {
        _chat = newChat;
        _statusMessage = 'Ready (offline)';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to reset chat:\n$e';
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _responseSub?.cancel();
    _promptController.dispose();
    _scrollController.dispose();
    unawaited(_chat?.close());
    unawaited(_model?.close());
    unawaited(_memoryDatabase?.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canSend =
        !_isInitializing &&
        !_isGenerating &&
        !_isProcessingData &&
        _chat != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Agent Local'),
        actions: [
          const SystemUsageGauge(),
          if (_kgService != null)
            ListenableBuilder(
              listenable: BackgroundProcessController.instance,
              builder: (context, _) {
                final proc = BackgroundProcessController.instance;
                final activeIcon = switch (proc.kind) {
                  BackgroundProcessKind.embeddings => Icons.layers_outlined,
                  BackgroundProcessKind.kgManual => Icons.edit_note,
                  BackgroundProcessKind.kgLlm => Icons.auto_awesome,
                  _ => Icons.account_tree_outlined,
                };
                final pct = proc.progress != null
                    ? ' (${(proc.progress! * 100).round()}%)'
                    : '';
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: ProcessRingIcon(
                    isActive: proc.isKgOrEmbeddingBusy,
                    size: 40,
                    strokeWidth: 2.6,
                    progress: proc.progress,
                    tooltip: proc.isKgOrEmbeddingBusy
                        ? '${proc.statusMessage ?? 'Knowledge & Files processing...'}$pct'
                        : 'Knowledge Graph & Files',
                    onPressed: _openKnowledgeGraph,
                    alternateChild: Icon(
                      activeIcon,
                      key: ValueKey(proc.kind),
                      size: 20,
                    ),
                    child: const Icon(Icons.account_tree_outlined, size: 22),
                  ),
                );
              },
            ),
          if (_chat != null && !_isGenerating && !_isProcessingData)
            IconButton(
              onPressed: _resetChat,
              tooltip: 'Clear conversation',
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StatusBanner(
                status: _statusMessage,
                isBusy: _isInitializing || _isGenerating || _isProcessingData,
                progress: _installProgress,
              ),
              const SizedBox(height: 12),
              Expanded(child: _buildOutputArea()),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _promptController,
                      enabled: canSend,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) {
                        if (canSend) _generate();
                      },
                      decoration: const InputDecoration(
                        hintText: 'Ask something...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_isGenerating)
                    IconButton.filled(
                      onPressed: _stopGeneration,
                      tooltip: 'Stop',
                      icon: const Icon(Icons.stop),
                    )
                  else
                    IconButton.filled(
                      onPressed: canSend ? _generate : null,
                      tooltip: 'Generate',
                      icon: const Icon(Icons.send),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOutputArea() {
    if (_isInitializing) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(
              value: _installProgress != null ? _installProgress! / 100 : null,
            ),
            const SizedBox(height: 16),
            Text(_statusMessage, textAlign: TextAlign.center),
          ],
        ),
      );
    }

    if (_errorMessage != null && _response.isEmpty) {
      return Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_errorMessage!, textAlign: TextAlign.center),
                if (!_isDesktop) ...[
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _initMemoryAndModel,
                    child: const Text('Retry'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    if (_lastPrompt.isEmpty && _response.isEmpty) {
      return const Center(
        child: Text(
          'Enter a prompt below to generate a response completely offline.',
          textAlign: TextAlign.center,
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: SingleChildScrollView(
        controller: _scrollController,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_lastPrompt.isNotEmpty) ...[
              Text('You', style: Theme.of(context).textTheme.labelMedium),
              const SizedBox(height: 4),
              SelectableText(_lastPrompt),
              const Divider(height: 24),
            ],
            Text('Gemma 3 1B', style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 4),
            if (_response.isEmpty && _isGenerating)
              const Text('Thinking...')
            else
              MarkdownResponseView(text: _response, isStreaming: _isGenerating),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.status,
    required this.isBusy,
    this.progress,
  });

  final String status;
  final bool isBusy;
  final int? progress;

  @override
  Widget build(BuildContext context) {
    final text = progress != null ? '$status ($progress%)' : status;
    return Row(
      children: [
        if (isBusy)
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Icon(
              Icons.offline_bolt,
              size: 16,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    );
  }
}
