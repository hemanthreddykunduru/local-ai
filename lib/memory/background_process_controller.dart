import 'package:flutter/foundation.dart';

enum BackgroundProcessKind {
  none,
  embeddings,
  kgManual,
  kgLlm,
  chatGenerating,
}

/// Global singleton state for tracking active heavy operations across
/// [KnowledgeGraphScreen] and the main chat screen so status, progress,
/// and mutual exclusion persist across navigation.
class BackgroundProcessController extends ChangeNotifier {
  BackgroundProcessController._();

  static final BackgroundProcessController instance =
      BackgroundProcessController._();

  BackgroundProcessKind _kind = BackgroundProcessKind.none;
  String? _activeTab; // 'files', 'embeddings', or null
  String? _statusMessage;
  double? _progress; // 0.0 to 1.0, or null if indeterminate
  bool _cancelRequested = false;

  BackgroundProcessKind get kind => _kind;
  String? get activeTab => _activeTab;
  String? get statusMessage => _statusMessage;
  double? get progress => _progress;
  bool get cancelRequested => _cancelRequested;

  bool get isBusy => _kind != BackgroundProcessKind.none;
  bool get isKgOrEmbeddingBusy =>
      _kind == BackgroundProcessKind.embeddings ||
      _kind == BackgroundProcessKind.kgManual ||
      _kind == BackgroundProcessKind.kgLlm;

  void start({
    required BackgroundProcessKind kind,
    String? activeTab,
    String? statusMessage,
    double? progress,
  }) {
    _kind = kind;
    _activeTab = activeTab;
    _statusMessage = statusMessage;
    _progress = progress;
    _cancelRequested = false;
    notifyListeners();
  }

  void update({String? statusMessage, double? progress}) {
    var changed = false;
    if (statusMessage != null && statusMessage != _statusMessage) {
      _statusMessage = statusMessage;
      changed = true;
    }
    if (progress != _progress) {
      _progress = progress;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void requestCancel() {
    if (!_cancelRequested) {
      _cancelRequested = true;
      notifyListeners();
    }
  }

  void finish({String? finalMessage}) {
    _kind = BackgroundProcessKind.none;
    _activeTab = null;
    _statusMessage = finalMessage;
    _progress = null;
    _cancelRequested = false;
    notifyListeners();
  }
}
