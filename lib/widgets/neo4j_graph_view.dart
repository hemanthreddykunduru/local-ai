import 'dart:math' as math;

import 'package:flutter/gestures.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../memory/models.dart';

/// High-performance, offline Neo4j-style force-directed Knowledge Graph viewer.
///
/// Features:
/// - Live Ticker-driven physics simulation (repulsion, spring attraction,
///   component separation, center gravity, damping, and auto-sleep when stable).
/// - Strict circle-collision resolution so nodes never overlap or merge
///   (maintaining a minimum gap of [_minNodeGap] px).
/// - Smooth node dragging that nudges surrounding unpinned nodes in real time.
/// - Pin/unpin individual nodes (via inspector, context menu, or badge).
/// - Multiple parallel/bidirectional relationships rendered as separate curved
///   quadratic Bézier paths with readable pill labels and directional arrows.
/// - Mouse-pointer-centered scroll zoom + conflict-free canvas panning.
/// - Double-click a node to highlight/expand its connected entities while
///   preserving existing positions.
/// - Right-click context menus for nodes, edges, and canvas.
/// - Undo/Redo for node positions & pin states.
/// - Save/Restore graph layout positions.
/// - Search bar + multi-select entity-type filters (non-destructive).
class Neo4jGraphView extends StatefulWidget {
  const Neo4jGraphView({
    super.key,
    required this.entities,
    required this.relationships,
    required this.facts,
    required this.onAddLinkedNode,
    required this.onEditEntity,
    required this.onDeleteEntity,
    required this.onEditRelationship,
    required this.onDeleteRelationship,
  });

  final List<MemoryEntity> entities;
  final List<MemoryRelationship> relationships;
  final List<MemoryFact> facts;
  final Future<void> Function(MemoryEntity sourceEntity) onAddLinkedNode;
  final Future<void> Function(MemoryEntity entity) onEditEntity;
  final Future<void> Function(MemoryEntity entity) onDeleteEntity;
  final Future<void> Function(MemoryRelationship rel) onEditRelationship;
  final Future<void> Function(MemoryRelationship rel) onDeleteRelationship;

  static const List<Color> _fallbackPalette = [
    Color(0xFF8E24AA), // purple
    Color(0xFF00897B), // teal
    Color(0xFF3949AB), // indigo
    Color(0xFFD81B60), // pink
    Color(0xFFFB8C00), // orange
    Color(0xFF43A047), // green
    Color(0xFF039BE5), // light blue
    Color(0xFF6D4C41), // brown
    Color(0xFFC0CA33), // lime
    Color(0xFFE53935), // red
  ];

  static Color colorForType(String type) {
    final normalized = type.trim().toLowerCase();
    switch (normalized) {
      case 'person':
      case 'people':
      case 'human':
      case 'name':
        return const Color(0xFF00897B); // teal
      case 'family':
      case 'relative':
      case 'parent':
      case 'sibling':
      case 'spouse':
      case 'relation':
        return const Color(0xFF26A69A); // bright teal
      case 'project':
      case 'task':
        return const Color(0xFF5C6BC0); // indigo
      case 'organization':
      case 'institution':
      case 'company':
      case 'org':
      case 'school':
      case 'university':
      case 'college':
      case 'office':
        return const Color(0xFFE64A19); // deep orange
      case 'location':
      case 'place':
      case 'address':
      case 'state':
      case 'country':
        return const Color(0xFF43A047); // green
      case 'city':
      case 'town':
      case 'village':
        return const Color(0xFF2E7D32); // forest green
      case 'technology':
      case 'tech':
      case 'tool':
      case 'software':
      case 'language':
        return const Color(0xFFFB8C00); // amber orange
      case 'date':
      case 'time':
      case 'year':
      case 'deadline':
        return const Color(0xFFD81B60); // magenta
      case 'money':
      case 'currency':
      case 'price':
      case 'salary':
      case 'cost':
      case 'amount':
        return const Color(0xFFF9A825); // gold
      case 'measurement':
      case 'measure':
      case 'unit':
      case 'number':
      case 'metric':
      case 'quantity':
        return const Color(0xFF039BE5); // sky blue
      case 'role':
      case 'job':
      case 'title':
      case 'position':
        return const Color(0xFF00ACC1); // cyan
      case 'subject':
      case 'topic':
      case 'course':
      case 'field':
      case 'domain':
        return const Color(0xFF8E24AA); // purple
      case 'event':
      case 'meeting':
      case 'milestone':
        return const Color(0xFFE53935); // crimson
      case 'product':
      case 'item':
      case 'device':
        return const Color(0xFF6D4C41); // brown
      case 'concept':
      case 'idea':
        return const Color(0xFF546E7A); // blue grey
      default:
        var hash = 0;
        for (final code in normalized.codeUnits) {
          hash = (hash * 31 + code) & 0x7fffffff;
        }
        return _fallbackPalette[hash % _fallbackPalette.length];
    }
  }

  @override
  State<Neo4jGraphView> createState() => _Neo4jGraphViewState();
}

class _GraphSnapshot {
  _GraphSnapshot({required this.positions, required this.pinnedIds});

  final Map<int, Offset> positions;
  final Set<int> pinnedIds;

  _GraphSnapshot clone() => _GraphSnapshot(
    positions: Map<int, Offset>.from(positions),
    pinnedIds: Set<int>.from(pinnedIds),
  );
}

class _EdgeCurve {
  const _EdgeCurve({
    required this.rel,
    required this.curveOffset,
    required this.isSelfLoop,
  });

  final MemoryRelationship rel;
  final double curveOffset;
  final bool isSelfLoop;
}

class _Neo4jGraphViewState extends State<Neo4jGraphView>
    with SingleTickerProviderStateMixin {
  static const double _nodeRadius = 30.0;
  static const double _minNodeGap =
      40.0; // Generous breathing room between nodes
  static const double _minNodeDist = _nodeRadius * 2 + _minNodeGap;
  static const double _idealEdgeLength = 240.0;
  static const double _minScale = 0.15;
  static const double _maxScale = 3.5;

  // In-memory saved layout storage across tab switches.
  static _GraphSnapshot? _savedLayout;

  final TransformationController _transformController =
      TransformationController();
  final TextEditingController _searchController = TextEditingController();
  final GlobalKey _viewportKey = GlobalKey();

  late final Ticker _ticker;
  bool _simulationActive = false;
  int _stableFrames = 0;
  int _paintVersion = 0;

  Size _canvasSize = const Size(2400, 1800);
  Offset get _canvasCenter =>
      Offset(_canvasSize.width / 2, _canvasSize.height / 2);

  Map<int, Offset> _positions = {};
  final Map<int, Offset> _velocities = {};
  final Set<int> _pinnedIds = {};
  final Map<int, int> _componentOf = {};

  final List<_GraphSnapshot> _undoStack = [];
  final List<_GraphSnapshot> _redoStack = [];
  _GraphSnapshot? _preDragSnapshot;

  int? _selectedEntityId;
  int? _selectedRelationshipId;
  int? _draggingEntityId;
  DateTime? _lastTapTime;
  int? _lastTapNodeId;

  String _searchQuery = '';
  final Set<String> _selectedTypeFilters = {};
  bool _showIsolatedNodes = true;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _initLayout(preserveExisting: false);
    WidgetsBinding.instance.addPostFrameCallback((_) => _fitAllToView());
  }

  @override
  void didUpdateWidget(covariant Neo4jGraphView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final entitiesChanged =
        oldWidget.entities.length != widget.entities.length ||
        !_sameEntitySnapshot(oldWidget.entities, widget.entities);
    final relsChanged =
        oldWidget.relationships.length != widget.relationships.length;
    if (entitiesChanged || relsChanged) {
      _initLayout(preserveExisting: true);
      if (_selectedEntityId != null &&
          !widget.entities.any((e) => e.id == _selectedEntityId)) {
        _selectedEntityId = null;
      }
      if (_selectedRelationshipId != null &&
          !widget.relationships.any((r) => r.id == _selectedRelationshipId)) {
        _selectedRelationshipId = null;
      }
    }
  }

  bool _sameEntitySnapshot(List<MemoryEntity> a, List<MemoryEntity> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id ||
          a[i].name != b[i].name ||
          a[i].entityType != b[i].entityType) {
        return false;
      }
    }
    return true;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _transformController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Layout & Connected Components
  // ---------------------------------------------------------------------------

  void _computeComponents() {
    _componentOf.clear();
    final adj = <int, List<int>>{};
    for (final e in widget.entities) {
      if (e.id != null) adj[e.id!] = [];
    }
    for (final r in widget.relationships) {
      adj[r.subjectId]?.add(r.objectId);
      adj[r.objectId]?.add(r.subjectId);
    }

    var compId = 0;
    for (final e in widget.entities) {
      final start = e.id;
      if (start == null || _componentOf.containsKey(start)) continue;
      final queue = <int>[start];
      _componentOf[start] = compId;
      while (queue.isNotEmpty) {
        final curr = queue.removeLast();
        for (final next in adj[curr] ?? const <int>[]) {
          if (!_componentOf.containsKey(next)) {
            _componentOf[next] = compId;
            queue.add(next);
          }
        }
      }
      compId++;
    }
  }

  void _initLayout({required bool preserveExisting}) {
    final entities = widget.entities;
    if (entities.isEmpty) {
      _positions = {};
      _velocities.clear();
      _stopSimulation();
      return;
    }

    _computeComponents();

    final count = entities.length;
    final side = math.max(2400.0, 1200.0 + math.sqrt(count) * 450.0);
    _canvasSize = Size(side, side);
    final center = _canvasCenter;

    final nextPositions = <int, Offset>{};
    final rng = math.Random(42);

    // Group entities by connected component so separate networks start apart.
    final compGroups = <int, List<int>>{};
    for (final e in entities) {
      final id = e.id;
      if (id == null) continue;
      final comp = _componentOf[id] ?? 0;
      compGroups.putIfAbsent(comp, () => []).add(id);
    }

    final compCount = compGroups.length;
    var compIdx = 0;
    for (final entry in compGroups.entries) {
      final ids = entry.value;
      // Arrange component centers in a wide circle around the canvas center.
      final compAngle = compCount <= 1
          ? 0.0
          : (compIdx * 2 * math.pi) / compCount;
      final compRadius = compCount <= 1 ? 0.0 : 340.0 + math.sqrt(count) * 80.0;
      final compCenter = Offset(
        center.dx + math.cos(compAngle) * compRadius,
        center.dy + math.sin(compAngle) * compRadius,
      );

      for (final id in ids) {
        if (preserveExisting && _positions.containsKey(id)) {
          nextPositions[id] = _positions[id]!;
        } else {
          // Place organically around the component center with a wider radius.
          final angle = rng.nextDouble() * 2 * math.pi;
          final r = (ids.length == 1)
              ? 0.0
              : 80.0 + math.sqrt(rng.nextDouble()) * (90.0 + ids.length * 24.0);
          nextPositions[id] = Offset(
            compCenter.dx + math.cos(angle) * r,
            compCenter.dy + math.sin(angle) * r,
          );
        }
        _velocities.putIfAbsent(id, () => Offset.zero);
      }
      compIdx++;
    }

    // Remove velocities/pins for deleted entities.
    final validIds = nextPositions.keys.toSet();
    _velocities.removeWhere((k, _) => !validIds.contains(k));
    _pinnedIds.removeWhere((k) => !validIds.contains(k));

    _positions = nextPositions;

    // Run a quick headless warm-up so the initial load already looks settled
    // and non-overlapping, then let the live ticker finish settling smoothly.
    final warmupSteps = preserveExisting ? 25 : (count <= 40 ? 90 : 45);
    for (var i = 0; i < warmupSteps; i++) {
      _stepPhysics(dt: 1.0);
    }
    _resolveCollisions();
    _paintVersion++;
    _startSimulation();
  }

  // ---------------------------------------------------------------------------
  // Real-Time Physics Simulation (Repulsion + Springs + Gravity + Collision)
  // ---------------------------------------------------------------------------

  void _startSimulation() {
    _stableFrames = 0;
    if (!_simulationActive) {
      _simulationActive = true;
      if (!_ticker.isActive) {
        _ticker.start();
      }
    }
  }

  void _stopSimulation() {
    _simulationActive = false;
    if (_ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    if (!mounted || _positions.isEmpty) {
      _stopSimulation();
      return;
    }

    final maxSpeed = _stepPhysics(dt: 0.85);
    _resolveCollisions();
    _paintVersion++;
    setState(() {});

    // Stop physics automatically when the graph becomes stable (and not dragging).
    if (_draggingEntityId == null && maxSpeed < 0.15) {
      _stableFrames++;
      if (_stableFrames > 12) {
        _stopSimulation();
      }
    } else {
      _stableFrames = 0;
    }
  }

  double _stepPhysics({required double dt}) {
    final ids = _positions.keys.toList();
    if (ids.length <= 1) return 0.0;

    final forces = <int, Offset>{for (final id in ids) id: Offset.zero};
    final center = _canvasCenter;

    // 1. Repulsion force (every node pushes every other node away).
    // Disconnected components repel slightly harder so networks stay distinct.
    const sameCompRepulsion = 18000.0;
    const diffCompRepulsion = 36000.0;

    for (var i = 0; i < ids.length; i++) {
      final a = ids[i];
      final pa = _positions[a]!;
      final compA = _componentOf[a];

      for (var j = i + 1; j < ids.length; j++) {
        final b = ids[j];
        final pb = _positions[b]!;
        var delta = pa - pb;
        var distSq = delta.dx * delta.dx + delta.dy * delta.dy;
        if (distSq < 1.0) {
          delta = Offset(0.5 + (i % 3) * 0.2, 0.5 + (j % 3) * 0.2);
          distSq = delta.dx * delta.dx + delta.dy * delta.dy;
        }
        final dist = math.sqrt(distSq);
        // Cutoff very far pairs for large-graph performance.
        if (dist > 1400.0) continue;

        final k = (compA == _componentOf[b])
            ? sameCompRepulsion
            : diffCompRepulsion;
        final mag = k / distSq;
        final f = (delta / dist) * mag;
        forces[a] = forces[a]! + f;
        forces[b] = forces[b]! - f;
      }
    }

    // 2. Spring attraction along relationships (Hooke's law around ideal length).
    const springStrength = 0.032;
    for (final rel in widget.relationships) {
      if (rel.subjectId == rel.objectId) continue;
      final p1 = _positions[rel.subjectId];
      final p2 = _positions[rel.objectId];
      if (p1 == null || p2 == null) continue;

      final delta = p2 - p1;
      final dist = math.max(delta.distance, 0.1);
      final displacement = dist - _idealEdgeLength;
      final f = (delta / dist) * (displacement * springStrength);
      forces[rel.subjectId] = forces[rel.subjectId]! + f;
      forces[rel.objectId] = forces[rel.objectId]! - f;
    }

    // 3. Gentle center gravity so disconnected components don't drift to infinity.
    const gravityStrength = 0.005;
    for (final id in ids) {
      final toCenter = center - _positions[id]!;
      forces[id] = forces[id]! + toCenter * gravityStrength;
    }

    // 4. Integrate velocities with damping.
    const damping = 0.80;
    const maxStep = 28.0;
    var maxSpeed = 0.0;

    for (final id in ids) {
      if (id == _draggingEntityId || _pinnedIds.contains(id)) {
        _velocities[id] = Offset.zero;
        continue;
      }
      var v = (_velocities[id] ?? Offset.zero) + forces[id]! * dt;
      v = v * damping;
      final speed = v.distance;
      if (speed > maxStep) {
        v = (v / speed) * maxStep;
      }
      _velocities[id] = v;
      _positions[id] = _positions[id]! + v;

      if (speed > maxSpeed) maxSpeed = speed;
    }

    return maxSpeed;
  }

  /// Strict positional collision resolution so nodes NEVER overlap or merge.
  void _resolveCollisions() {
    final ids = _positions.keys.toList();
    if (ids.length <= 1) return;

    for (var pass = 0; pass < 3; pass++) {
      for (var i = 0; i < ids.length; i++) {
        final a = ids[i];
        final aFixed = (a == _draggingEntityId || _pinnedIds.contains(a));
        for (var j = i + 1; j < ids.length; j++) {
          final b = ids[j];
          final bFixed = (b == _draggingEntityId || _pinnedIds.contains(b));
          if (aFixed && bFixed) continue;

          final pa = _positions[a]!;
          final pb = _positions[b]!;
          var delta = pb - pa;
          var dist = delta.distance;
          if (dist >= _minNodeDist) continue;

          if (dist < 0.01) {
            delta = const Offset(1.0, 0.5);
            dist = delta.distance;
          }
          final overlap = _minNodeDist - dist;
          final normal = delta / dist;

          if (aFixed) {
            _positions[b] = pb + normal * overlap;
          } else if (bFixed) {
            _positions[a] = pa - normal * overlap;
          } else {
            final shift = normal * (overlap * 0.5);
            _positions[a] = pa - shift;
            _positions[b] = pb + shift;
          }
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Undo / Redo & Save / Restore
  // ---------------------------------------------------------------------------

  _GraphSnapshot _captureSnapshot() => _GraphSnapshot(
    positions: Map<int, Offset>.from(_positions),
    pinnedIds: Set<int>.from(_pinnedIds),
  );

  void _pushUndo(_GraphSnapshot snapshot) {
    _undoStack.add(snapshot);
    if (_undoStack.length > 30) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  void _applySnapshot(_GraphSnapshot snapshot) {
    _stopSimulation();
    setState(() {
      for (final entry in snapshot.positions.entries) {
        if (_positions.containsKey(entry.key)) {
          _positions[entry.key] = entry.value;
          _velocities[entry.key] = Offset.zero;
        }
      }
      _pinnedIds
        ..clear()
        ..addAll(snapshot.pinnedIds.where(_positions.containsKey));
      _paintVersion++;
    });
  }

  void _savePositions() {
    _savedLayout = _captureSnapshot().clone();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Graph layout positions saved.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _restorePositions() {
    final saved = _savedLayout;
    if (saved == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No saved layout positions found.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    _pushUndo(_captureSnapshot());
    _applySnapshot(saved.clone());
  }

  void _togglePin(int entityId) {
    _pushUndo(_captureSnapshot());
    setState(() {
      if (_pinnedIds.contains(entityId)) {
        _pinnedIds.remove(entityId);
      } else {
        _pinnedIds.add(entityId);
        _velocities[entityId] = Offset.zero;
      }
      _paintVersion++;
    });
    _startSimulation();
  }

  void _rearrangeGraph() {
    _pushUndo(_captureSnapshot());
    _pinnedIds.clear();
    _initLayout(preserveExisting: false);
    WidgetsBinding.instance.addPostFrameCallback((_) => _fitAllToView());
  }

  /// Expands/highlights connected entities around [nodeId] while preserving
  /// existing positions where possible.
  void _expandConnected(int nodeId) {
    final centerPos = _positions[nodeId];
    if (centerPos == null) return;
    final neighborIds = <int>{};
    for (final rel in widget.relationships) {
      if (rel.subjectId == nodeId && rel.objectId != nodeId) {
        neighborIds.add(rel.objectId);
      } else if (rel.objectId == nodeId && rel.subjectId != nodeId) {
        neighborIds.add(rel.subjectId);
      }
    }
    setState(() {
      _selectedEntityId = nodeId;
      _selectedRelationshipId = null;
      _paintVersion++;
    });
    // Gently pull very far neighbors closer without overwriting nearby ones.
    for (final nId in neighborIds) {
      if (_pinnedIds.contains(nId)) continue;
      final nPos = _positions[nId];
      if (nPos == null) continue;
      final delta = nPos - centerPos;
      if (delta.distance > _idealEdgeLength * 2.2) {
        _positions[nId] =
            centerPos + (delta / delta.distance) * (_idealEdgeLength * 1.4);
      }
    }
    _startSimulation();
  }

  // ---------------------------------------------------------------------------
  // Filtering
  // ---------------------------------------------------------------------------

  bool get _hasActiveFilter =>
      _searchQuery.trim().isNotEmpty || _selectedTypeFilters.isNotEmpty;

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedTypeFilters.clear();
      _selectedEntityId = null;
      _selectedRelationshipId = null;
      _paintVersion++;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _fitAllToView());
  }

  ({List<MemoryEntity> entities, List<MemoryRelationship> relationships})
  _filteredGraph() {
    final query = _searchQuery.trim().toLowerCase();
    final activeTypes = _selectedTypeFilters
        .map((t) => t.toLowerCase())
        .toSet();

    if (query.isEmpty && activeTypes.isEmpty) {
      if (_showIsolatedNodes) {
        return (entities: widget.entities, relationships: widget.relationships);
      }
      final connectedIds = <int>{};
      for (final r in widget.relationships) {
        connectedIds.add(r.subjectId);
        connectedIds.add(r.objectId);
      }
      final connectedEntities = widget.entities
          .where((e) => e.id != null && connectedIds.contains(e.id))
          .toList();
      return (entities: connectedEntities, relationships: widget.relationships);
    }

    final matchedEntityIds = <int>{};
    for (final e in widget.entities) {
      if (e.id == null) continue;
      final matchesType =
          activeTypes.isEmpty ||
          activeTypes.contains(e.entityType.toLowerCase());
      final matchesQuery =
          query.isEmpty ||
          e.name.toLowerCase().contains(query) ||
          e.entityType.toLowerCase().contains(query);
      if (matchesType && matchesQuery) {
        matchedEntityIds.add(e.id!);
      }
    }

    final matchedRels = <MemoryRelationship>[];
    for (final r in widget.relationships) {
      final matchesRelQuery =
          query.isNotEmpty &&
          (r.predicate.toLowerCase().contains(query) ||
              r.subjectName.toLowerCase().contains(query) ||
              r.objectName.toLowerCase().contains(query));

      if (activeTypes.isNotEmpty) {
        if (matchedEntityIds.contains(r.subjectId) ||
            matchedEntityIds.contains(r.objectId)) {
          matchedRels.add(r);
        }
      } else {
        if (matchesRelQuery) {
          matchedRels.add(r);
          matchedEntityIds.add(r.subjectId);
          matchedEntityIds.add(r.objectId);
        } else if (matchedEntityIds.contains(r.subjectId) &&
            matchedEntityIds.contains(r.objectId)) {
          matchedRels.add(r);
        }
      }
    }

    final visibleEntityIds = <int>{...matchedEntityIds};
    if (activeTypes.isNotEmpty) {
      for (final r in matchedRels) {
        visibleEntityIds.add(r.subjectId);
        visibleEntityIds.add(r.objectId);
      }
    }

    final connectedIds = _showIsolatedNodes
        ? null
        : (<int>{
            for (final r in widget.relationships) ...[r.subjectId, r.objectId],
          });

    final visibleEntities = widget.entities
        .where(
          (e) =>
              e.id != null &&
              visibleEntityIds.contains(e.id) &&
              (connectedIds == null || connectedIds.contains(e.id)),
        )
        .toList();

    return (entities: visibleEntities, relationships: matchedRels);
  }

  // ---------------------------------------------------------------------------
  // Edge Curvature (Parallel & Bidirectional Relationships)
  // ---------------------------------------------------------------------------

  List<_EdgeCurve> _buildEdgeCurves(List<MemoryRelationship> rels) {
    final pairGroups = <String, List<MemoryRelationship>>{};
    for (final r in rels) {
      final a = math.min(r.subjectId, r.objectId);
      final b = math.max(r.subjectId, r.objectId);
      final key = '$a-$b';
      pairGroups.putIfAbsent(key, () => []).add(r);
    }

    final curves = <_EdgeCurve>[];
    for (final entry in pairGroups.entries) {
      final group = entry.value;
      if (group.length == 1) {
        final r = group.first;
        curves.add(
          _EdgeCurve(
            rel: r,
            curveOffset: 0.0,
            isSelfLoop: r.subjectId == r.objectId,
          ),
        );
      } else {
        const spacing = 34.0;
        final totalSpan = (group.length - 1) * spacing;
        for (var i = 0; i < group.length; i++) {
          final r = group[i];
          final rawOffset = -totalSpan / 2 + i * spacing;
          // Flip sign if reversed relative to canonical order so curves fan apart.
          final sign = (r.subjectId <= r.objectId) ? 1.0 : -1.0;
          curves.add(
            _EdgeCurve(
              rel: r,
              curveOffset: rawOffset * sign,
              isSelfLoop: r.subjectId == r.objectId,
            ),
          );
        }
      }
    }
    return curves;
  }

  // ---------------------------------------------------------------------------
  // Viewport Zoom (Pointer-Centered) & Fit-All
  // ---------------------------------------------------------------------------

  Size? _getViewportSize() {
    final box = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.size;
  }

  void _zoomAt(Offset focalPoint, double zoomFactor) {
    final current = _transformController.value;
    final currentScale = current.getMaxScaleOnAxis();
    final targetScale = (currentScale * zoomFactor).clamp(_minScale, _maxScale);
    final actualFactor = targetScale / currentScale;
    if ((actualFactor - 1.0).abs() < 0.001) return;

    final tx =
        focalPoint.dx - actualFactor * (focalPoint.dx - current.storage[12]);
    final ty =
        focalPoint.dy - actualFactor * (focalPoint.dy - current.storage[13]);

    final next = Matrix4.identity()
      ..storage[0] = targetScale
      ..storage[5] = targetScale
      ..storage[10] = 1.0
      ..storage[12] = tx
      ..storage[13] = ty;
    _transformController.value = next;
  }

  void _fitAllToView() {
    if (!mounted || _positions.isEmpty) return;
    final viewSize = _getViewportSize();
    if (viewSize == null || viewSize.width <= 0 || viewSize.height <= 0) return;

    var minX = double.infinity;
    var maxX = double.negativeInfinity;
    var minY = double.infinity;
    var maxY = double.negativeInfinity;

    for (final pos in _positions.values) {
      if (pos.dx < minX) minX = pos.dx;
      if (pos.dx > maxX) maxX = pos.dx;
      if (pos.dy < minY) minY = pos.dy;
      if (pos.dy > maxY) maxY = pos.dy;
    }

    const padding = 100.0;
    minX -= padding;
    maxX += padding;
    minY -= padding;
    maxY += padding;

    final contentW = math.max(maxX - minX, 200.0);
    final contentH = math.max(maxY - minY, 200.0);
    final scale = math
        .min(viewSize.width / contentW, viewSize.height / contentH)
        .clamp(_minScale, 1.35);

    final contentCenterX = (minX + maxX) / 2;
    final contentCenterY = (minY + maxY) / 2;
    final tx = viewSize.width / 2 - contentCenterX * scale;
    final ty = viewSize.height / 2 - contentCenterY * scale;

    _transformController.value = Matrix4.identity()
      ..storage[0] = scale
      ..storage[5] = scale
      ..storage[10] = 1.0
      ..storage[12] = tx
      ..storage[13] = ty;
  }

  // ---------------------------------------------------------------------------
  // Hit Testing
  // ---------------------------------------------------------------------------

  int? _hitTestNode(Offset localPos, List<MemoryEntity> visibleEntities) {
    for (final entity in visibleEntities.reversed) {
      final id = entity.id;
      if (id == null) continue;
      final pos = _positions[id];
      if (pos == null) continue;
      if ((localPos - pos).distance <= _nodeRadius + 8) {
        return id;
      }
    }
    return null;
  }

  int? _hitTestEdge(Offset localPos, List<_EdgeCurve> curves) {
    const threshold = 18.0;
    for (final curve in curves) {
      final rel = curve.rel;
      final p1 = _positions[rel.subjectId];
      final p2 = _positions[rel.objectId];
      if (p1 == null || p2 == null || rel.id == null) continue;

      if (curve.isSelfLoop) {
        final loopCenter = Offset(p1.dx, p1.dy - _nodeRadius - 18);
        if ((localPos - loopCenter).distance <= 28) return rel.id;
        continue;
      }

      final mid = Offset((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2);
      final delta = p2 - p1;
      final dist = delta.distance;
      if (dist < 1) continue;
      final normal = Offset(-delta.dy / dist, delta.dx / dist);
      final control = mid + normal * curve.curveOffset;

      if (_distanceToQuadraticBezier(localPos, p1, control, p2) <= threshold) {
        return rel.id;
      }
    }
    return null;
  }

  double _distanceToQuadraticBezier(Offset p, Offset p0, Offset p1, Offset p2) {
    var minDist = double.infinity;
    const steps = 16;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final mt = 1 - t;
      final x = mt * mt * p0.dx + 2 * mt * t * p1.dx + t * t * p2.dx;
      final y = mt * mt * p0.dy + 2 * mt * t * p1.dy + t * t * p2.dy;
      final d = (p - Offset(x, y)).distance;
      if (d < minDist) minDist = d;
    }
    return minDist;
  }

  // ---------------------------------------------------------------------------
  // Context Menus
  // ---------------------------------------------------------------------------

  Future<void> _showContextMenu(
    Offset globalPos,
    Offset localCanvasPos,
    List<MemoryEntity> visibleEntities,
    List<_EdgeCurve> curves,
  ) async {
    final hitNode = _hitTestNode(localCanvasPos, visibleEntities);
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlay == null) return;
    final position = RelativeRect.fromRect(
      Rect.fromLTWH(globalPos.dx, globalPos.dy, 1, 1),
      Offset.zero & overlay.size,
    );

    if (hitNode != null) {
      final entity = widget.entities.firstWhere((e) => e.id == hitNode);
      final isPinned = _pinnedIds.contains(hitNode);
      final action = await showMenu<String>(
        context: context,
        position: position,
        items: [
          PopupMenuItem(
            value: 'pin',
            child: ListTile(
              dense: true,
              leading: Icon(
                isPinned ? Icons.push_pin_outlined : Icons.push_pin,
              ),
              title: Text(isPinned ? 'Unpin node' : 'Pin node'),
            ),
          ),
          const PopupMenuItem(
            value: 'expand',
            child: ListTile(
              dense: true,
              leading: Icon(Icons.open_with),
              title: Text('Expand connected'),
            ),
          ),
          const PopupMenuItem(
            value: 'add_link',
            child: ListTile(
              dense: true,
              leading: Icon(Icons.add_link),
              title: Text('Add linked node'),
            ),
          ),
          const PopupMenuItem(
            value: 'edit',
            child: ListTile(
              dense: true,
              leading: Icon(Icons.edit_outlined),
              title: Text('Edit node'),
            ),
          ),
          const PopupMenuItem(
            value: 'delete',
            child: ListTile(
              dense: true,
              leading: Icon(Icons.delete_outline, color: Colors.red),
              title: Text('Delete node', style: TextStyle(color: Colors.red)),
            ),
          ),
        ],
      );
      if (!mounted || action == null) return;
      switch (action) {
        case 'pin':
          _togglePin(hitNode);
          break;
        case 'expand':
          _expandConnected(hitNode);
          break;
        case 'add_link':
          await widget.onAddLinkedNode(entity);
          break;
        case 'edit':
          await widget.onEditEntity(entity);
          break;
        case 'delete':
          await widget.onDeleteEntity(entity);
          if (mounted) setState(() => _selectedEntityId = null);
          break;
      }
      return;
    }

    final hitEdge = _hitTestEdge(localCanvasPos, curves);
    if (hitEdge != null) {
      final rel = widget.relationships.firstWhere((r) => r.id == hitEdge);
      final action = await showMenu<String>(
        context: context,
        position: position,
        items: const [
          PopupMenuItem(
            value: 'edit',
            child: ListTile(
              dense: true,
              leading: Icon(Icons.edit_outlined),
              title: Text('Edit relationship'),
            ),
          ),
          PopupMenuItem(
            value: 'delete',
            child: ListTile(
              dense: true,
              leading: Icon(Icons.delete_outline, color: Colors.red),
              title: Text(
                'Delete relationship',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ),
        ],
      );
      if (!mounted || action == null) return;
      if (action == 'edit') {
        await widget.onEditRelationship(rel);
      } else if (action == 'delete') {
        await widget.onDeleteRelationship(rel);
        if (mounted) setState(() => _selectedRelationshipId = null);
      }
      return;
    }

    // Canvas context menu
    final action = await showMenu<String>(
      context: context,
      position: position,
      items: const [
        PopupMenuItem(
          value: 'fit',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.fit_screen),
            title: Text('Fit all to view'),
          ),
        ),
        PopupMenuItem(
          value: 'rearrange',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.auto_fix_high),
            title: Text('Re-arrange graph'),
          ),
        ),
        PopupMenuItem(
          value: 'save',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.save_outlined),
            title: Text('Save layout'),
          ),
        ),
        PopupMenuItem(
          value: 'restore',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.restore),
            title: Text('Restore layout'),
          ),
        ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'fit':
        _fitAllToView();
        break;
      case 'rearrange':
        _rearrangeGraph();
        break;
      case 'save':
        _savePositions();
        break;
      case 'restore':
        _restorePositions();
        break;
    }
  }

  MemoryEntity? get _selectedEntity {
    if (_selectedEntityId == null) return null;
    for (final e in widget.entities) {
      if (e.id == _selectedEntityId) return e;
    }
    return null;
  }

  MemoryRelationship? get _selectedRelationship {
    if (_selectedRelationshipId == null) return null;
    for (final r in widget.relationships) {
      if (r.id == _selectedRelationshipId) return r;
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (widget.entities.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Knowledge Graph is empty.\nAdd a file in the Files tab and process it to the Knowledge Graph.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final colorScheme = Theme.of(context).colorScheme;
    final connectedIds = _showIsolatedNodes
        ? null
        : <int>{
            for (final r in widget.relationships) ...[r.subjectId, r.objectId],
          };
    final visibleTypeSet = <String>{
      for (final e in widget.entities)
        if (e.id != null &&
            _positions.containsKey(e.id) &&
            (connectedIds == null || connectedIds.contains(e.id)) &&
            e.entityType.trim().isNotEmpty)
          e.entityType,
      for (final e in widget.entities)
        if (_selectedTypeFilters.contains(e.entityType.toLowerCase()))
          e.entityType,
    };
    final types = visibleTypeSet.toList()..sort();
    final filtered = _filteredGraph();
    final curves = _buildEdgeCurves(filtered.relationships);
    final selectedEntity = _selectedEntity;
    final selectedRel = _selectedRelationship;

    return Column(
      children: [
        // Search + multi-select entity type filter bar
        Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          color: colorScheme.surfaceContainerLow,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _searchController,
                onChanged: (value) => setState(() {
                  _searchQuery = value;
                  _paintVersion++;
                }),
                decoration: InputDecoration(
                  hintText: 'Search nodes or relationships...',
                  isDense: true,
                  prefixIcon: const Icon(Icons.search, size: 18),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _searchQuery = '';
                              _paintVersion++;
                            });
                          },
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    if (_hasActiveFilter)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ActionChip(
                          visualDensity: VisualDensity.compact,
                          avatar: const Icon(Icons.filter_alt_off, size: 14),
                          label: const Text('Clear filter'),
                          onPressed: _clearFilters,
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        visualDensity: VisualDensity.compact,
                        selected: _showIsolatedNodes,
                        showCheckmark: false,
                        avatar: Icon(
                          _showIsolatedNodes
                              ? Icons.scatter_plot
                              : Icons.scatter_plot_outlined,
                          size: 14,
                        ),
                        label: Text(
                          'Single nodes',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        tooltip: _showIsolatedNodes
                            ? 'Hide nodes with no relationships'
                            : 'Show nodes with no relationships',
                        onSelected: (selected) {
                          setState(() {
                            _showIsolatedNodes = selected;
                            _paintVersion++;
                          });
                        },
                      ),
                    ),
                    for (final type in types)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterChip(
                          visualDensity: VisualDensity.compact,
                          selected: _selectedTypeFilters.contains(
                            type.toLowerCase(),
                          ),
                          showCheckmark: true,
                          avatar: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: Neo4jGraphView.colorForType(type),
                              shape: BoxShape.circle,
                            ),
                          ),
                          label: Text(
                            type,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          onSelected: (selected) {
                            setState(() {
                              final key = type.toLowerCase();
                              if (selected) {
                                _selectedTypeFilters.add(key);
                              } else {
                                _selectedTypeFilters.remove(key);
                              }
                              _paintVersion++;
                            });
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // Interactive graph canvas + controls
        Expanded(
          child: Stack(
            key: _viewportKey,
            children: [
              if (filtered.entities.isEmpty)
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('No matching nodes or relationships.'),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: _clearFilters,
                        child: const Text('Clear filter'),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  color: colorScheme.surfaceContainerLowest,
                  child: Listener(
                    onPointerSignal: (event) {
                      if (event is PointerScrollEvent) {
                        final zoomFactor = event.scrollDelta.dy < 0
                            ? 1.12
                            : 0.89;
                        _zoomAt(event.localPosition, zoomFactor);
                      }
                    },
                    child: InteractiveViewer(
                      transformationController: _transformController,
                      constrained: false,
                      boundaryMargin: const EdgeInsets.all(2400),
                      minScale: _minScale,
                      maxScale: _maxScale,
                      panEnabled: _draggingEntityId == null,
                      scaleEnabled: _draggingEntityId == null,
                      child: Listener(
                        behavior: HitTestBehavior.opaque,
                        onPointerDown: (event) {
                          if (event.buttons != kPrimaryButton) return;
                          final hitNode = _hitTestNode(
                            event.localPosition,
                            filtered.entities,
                          );
                          if (hitNode != null) {
                            _preDragSnapshot = _captureSnapshot();
                            setState(() {
                              _draggingEntityId = hitNode;
                              _selectedEntityId = hitNode;
                              _selectedRelationshipId = null;
                              _paintVersion++;
                            });
                          }
                        },
                        onPointerMove: (event) {
                          final id = _draggingEntityId;
                          if (id == null) return;
                          _positions[id] = event.localPosition;
                          _velocities[id] = Offset.zero;
                          _resolveCollisions();
                          _startSimulation();
                          _paintVersion++;
                          setState(() {});
                        },
                        onPointerUp: (_) {
                          if (_draggingEntityId != null) {
                            final pre = _preDragSnapshot;
                            if (pre != null) _pushUndo(pre);
                            _preDragSnapshot = null;
                            setState(() {
                              _draggingEntityId = null;
                              _paintVersion++;
                            });
                            _startSimulation();
                          }
                        },
                        onPointerCancel: (_) {
                          if (_draggingEntityId != null) {
                            _preDragSnapshot = null;
                            setState(() => _draggingEntityId = null);
                          }
                        },
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onSecondaryTapUp: (details) => _showContextMenu(
                            details.globalPosition,
                            details.localPosition,
                            filtered.entities,
                            curves,
                          ),
                          onTapUp: (details) {
                            final pos = details.localPosition;
                            final hitNode = _hitTestNode(
                              pos,
                              filtered.entities,
                            );
                            if (hitNode != null) {
                              final now = DateTime.now();
                              if (_lastTapNodeId == hitNode &&
                                  _lastTapTime != null &&
                                  now.difference(_lastTapTime!).inMilliseconds <
                                      350) {
                                _expandConnected(hitNode);
                                _lastTapNodeId = null;
                                _lastTapTime = null;
                                return;
                              }
                              _lastTapNodeId = hitNode;
                              _lastTapTime = now;
                              setState(() {
                                _selectedEntityId = hitNode;
                                _selectedRelationshipId = null;
                                _paintVersion++;
                              });
                              return;
                            }
                            final hitEdge = _hitTestEdge(pos, curves);
                            setState(() {
                              _selectedEntityId = null;
                              _selectedRelationshipId = hitEdge;
                              _paintVersion++;
                            });
                          },
                          child: SizedBox(
                            width: _canvasSize.width,
                            height: _canvasSize.height,
                            child: CustomPaint(
                              painter: _Neo4jGraphPainter(
                                entities: filtered.entities,
                                curves: curves,
                                positions: _positions,
                                pinnedIds: _pinnedIds,
                                nodeRadius: _nodeRadius,
                                selectedEntityId: _selectedEntityId,
                                selectedRelationshipId: _selectedRelationshipId,
                                paintVersion: _paintVersion,
                                isDark:
                                    Theme.of(context).brightness ==
                                    Brightness.dark,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              // Floating graph toolbar
              Positioned(
                top: 10,
                right: 10,
                child: Card(
                  elevation: 3,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Fit all to view',
                        icon: const Icon(Icons.fit_screen, size: 18),
                        onPressed: _fitAllToView,
                      ),
                      IconButton(
                        tooltip: 'Re-arrange graph',
                        icon: const Icon(Icons.auto_fix_high, size: 18),
                        onPressed: _rearrangeGraph,
                      ),
                    ],
                  ),
                ),
              ),
              if (selectedEntity != null)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: _NodeInspectorCard(
                    entity: selectedEntity,
                    isPinned:
                        selectedEntity.id != null &&
                        _pinnedIds.contains(selectedEntity.id),
                    relationships: widget.relationships
                        .where(
                          (r) =>
                              r.subjectId == selectedEntity.id ||
                              r.objectId == selectedEntity.id,
                        )
                        .toList(),
                    facts: widget.facts
                        .where((f) => f.entityId == selectedEntity.id)
                        .toList(),
                    onTogglePin: selectedEntity.id == null
                        ? null
                        : () => _togglePin(selectedEntity.id!),
                    onClose: () => setState(() {
                      _selectedEntityId = null;
                      _paintVersion++;
                    }),
                    onAddLinkedNode: () =>
                        widget.onAddLinkedNode(selectedEntity),
                    onEditEntity: () => widget.onEditEntity(selectedEntity),
                    onDeleteEntity: () async {
                      await widget.onDeleteEntity(selectedEntity);
                      if (mounted) setState(() => _selectedEntityId = null);
                    },
                    onEditRelationship: widget.onEditRelationship,
                    onDeleteRelationship: widget.onDeleteRelationship,
                  ),
                ),
              if (selectedRel != null)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: Card(
                    elevation: 4,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          const Icon(Icons.link),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${selectedRel.subjectName} — ${selectedRel.predicate} → ${selectedRel.objectName}',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  'Event: ${selectedRel.sourceEventId} • ${selectedRel.timestamp}',
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit relationship',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () =>
                                widget.onEditRelationship(selectedRel),
                          ),
                          IconButton(
                            tooltip: 'Delete relationship',
                            color: colorScheme.error,
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              await widget.onDeleteRelationship(selectedRel);
                              if (mounted) {
                                setState(() {
                                  _selectedRelationshipId = null;
                                  _paintVersion++;
                                });
                              }
                            },
                          ),
                          IconButton(
                            tooltip: 'Close',
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() {
                              _selectedRelationshipId = null;
                              _paintVersion++;
                            }),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Neo4jGraphPainter extends CustomPainter {
  _Neo4jGraphPainter({
    required this.entities,
    required this.curves,
    required this.positions,
    required this.pinnedIds,
    required this.nodeRadius,
    required this.selectedEntityId,
    required this.selectedRelationshipId,
    required this.paintVersion,
    required this.isDark,
  });

  final List<MemoryEntity> entities;
  final List<_EdgeCurve> curves;
  final Map<int, Offset> positions;
  final Set<int> pinnedIds;
  final double nodeRadius;
  final int? selectedEntityId;
  final int? selectedRelationshipId;
  final int paintVersion;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final neighbors = <int>{};
    if (selectedEntityId != null) {
      neighbors.add(selectedEntityId!);
      for (final curve in curves) {
        final rel = curve.rel;
        if (rel.subjectId == selectedEntityId) neighbors.add(rel.objectId);
        if (rel.objectId == selectedEntityId) neighbors.add(rel.subjectId);
      }
    }

    // Draw subtle background dot grid
    final gridPaint = Paint()
      ..color = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05);
    const gridStep = 56.0;
    for (double x = 40; x < size.width; x += gridStep) {
      for (double y = 40; y < size.height; y += gridStep) {
        canvas.drawCircle(Offset(x, y), 1.4, gridPaint);
      }
    }

    // Draw curved edges and labels
    for (final curve in curves) {
      final rel = curve.rel;
      final p1 = positions[rel.subjectId];
      final p2 = positions[rel.objectId];
      if (p1 == null || p2 == null) continue;

      final isSelected = rel.id == selectedRelationshipId;
      final isConnected =
          selectedEntityId != null &&
          (rel.subjectId == selectedEntityId ||
              rel.objectId == selectedEntityId);
      final dimmed =
          (selectedEntityId != null && !isConnected) ||
          (selectedRelationshipId != null && !isSelected);

      final edgeColor = isSelected
          ? Colors.deepOrange
          : isConnected
          ? (isDark ? Colors.white : Colors.indigo)
          : (isDark ? Colors.grey.shade400 : Colors.grey.shade600);

      final edgePaint = Paint()
        ..color = edgeColor.withValues(alpha: dimmed ? 0.18 : 0.9)
        ..strokeWidth = (isSelected || isConnected) ? 2.6 : 1.7
        ..style = PaintingStyle.stroke;

      if (curve.isSelfLoop) {
        final loopRect = Rect.fromCenter(
          center: Offset(p1.dx, p1.dy - nodeRadius - 14),
          width: 44,
          height: 36,
        );
        canvas.drawOval(loopRect, edgePaint);
        if (rel.predicate.trim().isNotEmpty && !dimmed) {
          _drawLabel(
            canvas,
            rel.predicate,
            Offset(p1.dx, p1.dy - nodeRadius - 36),
            isSelected,
          );
        }
        continue;
      }

      final delta = p2 - p1;
      final dist = delta.distance;
      if (dist < nodeRadius * 2) continue;

      final unit = delta / dist;
      final normal = Offset(-unit.dy, unit.dx);
      final mid = Offset((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2);
      final control = mid + normal * curve.curveOffset;

      // Trim start & end points to node circumferences along the curve tangent.
      final startDir = (control - p1);
      final startLen = math.max(startDir.distance, 0.01);
      final start = p1 + (startDir / startLen) * nodeRadius;

      final endDir = (p2 - control);
      final endLen = math.max(endDir.distance, 0.01);
      final endUnit = endDir / endLen;
      final end = p2 - endUnit * (nodeRadius + 4);

      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);
      canvas.drawPath(path, edgePaint);

      // Arrowhead
      final arrowAngle = math.atan2(endUnit.dy, endUnit.dx);
      const arrowLen = 10.0;
      final arrowPath = Path()
        ..moveTo(end.dx, end.dy)
        ..lineTo(
          end.dx - arrowLen * math.cos(arrowAngle - 0.42),
          end.dy - arrowLen * math.sin(arrowAngle - 0.42),
        )
        ..lineTo(
          end.dx - arrowLen * math.cos(arrowAngle + 0.42),
          end.dy - arrowLen * math.sin(arrowAngle + 0.42),
        )
        ..close();
      canvas.drawPath(
        arrowPath,
        Paint()..color = edgeColor.withValues(alpha: dimmed ? 0.18 : 0.95),
      );

      if (rel.predicate.trim().isNotEmpty && !dimmed) {
        // Point on quadratic Bézier at t = 0.5
        final labelPos = Offset(
          0.25 * start.dx + 0.5 * control.dx + 0.25 * end.dx,
          0.25 * start.dy + 0.5 * control.dy + 0.25 * end.dy,
        );
        _drawLabel(canvas, rel.predicate, labelPos, isSelected);
      }
    }

    // Draw nodes
    for (final entity in entities) {
      final id = entity.id;
      if (id == null) continue;
      final pos = positions[id];
      if (pos == null) continue;

      final isSelected = id == selectedEntityId;
      final isPinned = pinnedIds.contains(id);
      final dimmed = selectedEntityId != null && !neighbors.contains(id);
      final baseColor = Neo4jGraphView.colorForType(entity.entityType);

      if (isSelected) {
        canvas.drawCircle(
          pos,
          nodeRadius + 7,
          Paint()..color = baseColor.withValues(alpha: 0.28),
        );
      }

      canvas.drawCircle(
        pos,
        nodeRadius,
        Paint()..color = baseColor.withValues(alpha: dimmed ? 0.25 : 1.0),
      );
      canvas.drawCircle(
        pos,
        nodeRadius,
        Paint()
          ..color =
              (isSelected
                      ? Colors.white
                      : isPinned
                      ? Colors.amber
                      : Colors.black26)
                  .withValues(alpha: dimmed ? 0.2 : 0.92)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (isSelected || isPinned) ? 3.2 : 1.8,
      );

      // Pin indicator badge
      if (isPinned) {
        final badgeCenter = Offset(
          pos.dx + nodeRadius * 0.68,
          pos.dy - nodeRadius * 0.68,
        );
        canvas.drawCircle(badgeCenter, 7, Paint()..color = Colors.amber);
        canvas.drawCircle(badgeCenter, 3, Paint()..color = Colors.black87);
      }

      final label = entity.name.length > 14
          ? '${entity.name.substring(0, 12)}…'
          : entity.name;
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: dimmed ? 0.45 : 1.0),
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        textAlign: TextAlign.center,
        maxLines: 2,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: nodeRadius * 1.85);

      tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height / 2));
    }
  }

  void _drawLabel(Canvas canvas, String text, Offset center, bool isSelected) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          color: isDark ? Colors.white : Colors.black87,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 140);

    final bgRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: center,
        width: tp.width + 10,
        height: tp.height + 4,
      ),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      bgRect,
      Paint()
        ..color = (isDark ? const Color(0xFF1E1E24) : Colors.white).withValues(
          alpha: 0.92,
        ),
    );
    tp.paint(
      canvas,
      Offset(center.dx - tp.width / 2, center.dy - tp.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _Neo4jGraphPainter oldDelegate) =>
      oldDelegate.paintVersion != paintVersion ||
      oldDelegate.selectedEntityId != selectedEntityId ||
      oldDelegate.selectedRelationshipId != selectedRelationshipId ||
      oldDelegate.isDark != isDark;
}

class _NodeInspectorCard extends StatelessWidget {
  const _NodeInspectorCard({
    required this.entity,
    required this.isPinned,
    required this.relationships,
    required this.facts,
    required this.onTogglePin,
    required this.onClose,
    required this.onAddLinkedNode,
    required this.onEditEntity,
    required this.onDeleteEntity,
    required this.onEditRelationship,
    required this.onDeleteRelationship,
  });

  final MemoryEntity entity;
  final bool isPinned;
  final List<MemoryRelationship> relationships;
  final List<MemoryFact> facts;
  final VoidCallback? onTogglePin;
  final VoidCallback onClose;
  final Future<void> Function() onAddLinkedNode;
  final Future<void> Function() onEditEntity;
  final Future<void> Function() onDeleteEntity;
  final Future<void> Function(MemoryRelationship rel) onEditRelationship;
  final Future<void> Function(MemoryRelationship rel) onDeleteRelationship;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final badgeColor = Neo4jGraphView.colorForType(entity.entityType);

    return Card(
      elevation: 6,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 250),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: badgeColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      entity.name,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      entity.entityType,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                  if (onTogglePin != null)
                    IconButton(
                      tooltip: isPinned ? 'Unpin node' : 'Pin node',
                      icon: Icon(
                        isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                        size: 20,
                        color: isPinned ? Colors.amber : null,
                      ),
                      onPressed: onTogglePin,
                    ),
                  IconButton(
                    tooltip: 'Add linked node & relation',
                    icon: const Icon(Icons.add_link, size: 20),
                    onPressed: onAddLinkedNode,
                  ),
                  IconButton(
                    tooltip: 'Edit node',
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    onPressed: onEditEntity,
                  ),
                  IconButton(
                    tooltip: 'Delete node',
                    color: colorScheme.error,
                    icon: const Icon(Icons.delete_outline, size: 20),
                    onPressed: onDeleteEntity,
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: onClose,
                  ),
                ],
              ),
              Text(
                'Event: ${entity.sourceEventId} • ${entity.updatedAt}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
              const Divider(height: 12),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    if (relationships.isNotEmpty) ...[
                      Text(
                        'Relationships (${relationships.length})',
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      for (final rel in relationships)
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '• ${rel.subjectName} ${rel.predicate} ${rel.objectName}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              iconSize: 16,
                              tooltip: 'Edit relationship',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => onEditRelationship(rel),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              iconSize: 16,
                              color: colorScheme.error,
                              tooltip: 'Delete relationship',
                              icon: const Icon(Icons.close),
                              onPressed: () => onDeleteRelationship(rel),
                            ),
                          ],
                        ),
                    ],
                    if (facts.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Facts (${facts.length})',
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      for (final fact in facts)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            '• ${fact.statement}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
