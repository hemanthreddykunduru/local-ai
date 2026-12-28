import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../memory/models.dart';

/// High-performance, offline Neo4j-style force-directed Knowledge Graph viewer.
///
/// Features:
/// - Bounded Fruchterman-Reingold force-directed layout computed once per
///   graph change (not every paint frame).
/// - Search bar matching both nodes (name/type) and relationships (predicate).
/// - Multi-select entity-type filter chips + Clear filter action.
/// - Smooth pan & pinch-zoom (`InteractiveViewer` owns pan gestures without
///   competing drag handlers).
/// - On-canvas Mermaid-style directional pad (Up/Down/Left/Right), Zoom In/Out,
///   Reset/Fit-all, and Lock/Unlock pan-zoom.
/// - Node/edge selection with Add Linked Node, Edit Node, Delete Node,
///   Edit Relationship, and Delete Relationship actions.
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
        // Deterministic unique color for any other custom entity type.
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

class _Neo4jGraphViewState extends State<Neo4jGraphView> {
  static const double _nodeRadius = 30.0;
  static const double _minScale = 0.15;
  static const double _maxScale = 3.5;

  final TransformationController _transformController =
      TransformationController();
  final TextEditingController _searchController = TextEditingController();
  final GlobalKey _viewportKey = GlobalKey();

  Size _canvasSize = const Size(2200, 1600);
  Map<int, Offset> _positions = {};
  int? _selectedEntityId;
  int? _selectedRelationshipId;
  int? _draggingEntityId;

  String _searchQuery = '';
  final Set<String> _selectedTypeFilters = {};

  @override
  void initState() {
    super.initState();
    _recomputeLayout();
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
      _recomputeLayout();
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

  bool get _hasActiveFilter =>
      _searchQuery.trim().isNotEmpty || _selectedTypeFilters.isNotEmpty;

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedTypeFilters.clear();
      _selectedEntityId = null;
      _selectedRelationshipId = null;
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
      return (entities: widget.entities, relationships: widget.relationships);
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

    final visibleEntities = widget.entities
        .where((e) => e.id != null && visibleEntityIds.contains(e.id))
        .toList();

    return (entities: visibleEntities, relationships: matchedRels);
  }

  Size? _getViewportSize() {
    final box = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.size;
  }

  /// Fits all currently laid-out nodes cleanly inside the visible viewport.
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

    const padding = 90.0;
    minX -= padding;
    maxX += padding;
    minY -= padding;
    maxY += padding;

    final contentW = math.max(maxX - minX, 200.0);
    final contentH = math.max(maxY - minY, 200.0);
    final scale = math.min(
      viewSize.width / contentW,
      viewSize.height / contentH,
    ).clamp(_minScale, 1.4);

    final contentCenterX = (minX + maxX) / 2;
    final contentCenterY = (minY + maxY) / 2;
    final tx = viewSize.width / 2 - contentCenterX * scale;
    final ty = viewSize.height / 2 - contentCenterY * scale;

    _transformController.value = Matrix4.identity()
      ..translateByDouble(tx, ty, 0.0, 1.0)
      ..scaleByDouble(scale, scale, 1.0, 1.0);
  }

  /// Organic, non-orderly force-directed layout inside a circular region
  /// whose circumference grows dynamically with the number of nodes (Neo4j style).
  void _recomputeLayout() {
    final entities = widget.entities;
    if (entities.isEmpty) {
      _positions = {};
      return;
    }

    final count = entities.length;
    // Grow circle radius (and therefore circumference) with node count.
    final circleRadius = math.max(260.0, 140.0 + math.sqrt(count) * 140.0);
    final side = (circleRadius + 140.0) * 2;
    _canvasSize = Size(side, side);

    final center = Offset(side / 2, side / 2);
    final positions = <int, Offset>{};

    // Deterministic pseudo-random organic placement inside the circle
    // (non-orderly, no rigid ring or rectangle).
    final rng = math.Random(42);
    for (var i = 0; i < count; i++) {
      final id = entities[i].id;
      if (id == null) continue;
      final angle = rng.nextDouble() * 2 * math.pi;
      final dist = circleRadius * (0.18 + 0.72 * math.sqrt(rng.nextDouble()));
      positions[id] = Offset(
        center.dx + dist * math.cos(angle),
        center.dy + dist * math.sin(angle),
      );
    }

    if (count == 1) {
      _positions = positions;
      return;
    }

    final area = math.pi * circleRadius * circleRadius;
    final k = math.sqrt(area / count) * 0.85;
    final iterations = count <= 25 ? 110 : (count <= 60 ? 70 : 45);
    var temp = circleRadius * 0.14;
    final cooling = temp / iterations;

    final ids = positions.keys.toList();
    final disp = <int, Offset>{};

    for (var iter = 0; iter < iterations; iter++) {
      for (final id in ids) {
        disp[id] = Offset.zero;
      }

      for (var i = 0; i < ids.length; i++) {
        final v = ids[i];
        for (var j = i + 1; j < ids.length; j++) {
          final u = ids[j];
          var delta = positions[v]! - positions[u]!;
          var dist = delta.distance;
          if (dist < 0.01) {
            delta = Offset(
              0.5 + rng.nextDouble() * 0.4,
              0.5 + rng.nextDouble() * 0.4,
            );
            dist = delta.distance;
          }
          final repForce = (k * k) / dist;
          final offset = (delta / dist) * repForce;
          disp[v] = disp[v]! + offset;
          disp[u] = disp[u]! - offset;
        }
      }

      for (final rel in widget.relationships) {
        final p1 = positions[rel.subjectId];
        final p2 = positions[rel.objectId];
        if (p1 == null || p2 == null || rel.subjectId == rel.objectId) continue;
        final delta = p1 - p2;
        final dist = math.max(delta.distance, 0.01);
        final attForce = (dist * dist) / k;
        final offset = (delta / dist) * attForce;
        disp[rel.subjectId] = disp[rel.subjectId]! - offset;
        disp[rel.objectId] = disp[rel.objectId]! + offset;
      }

      for (final id in ids) {
        final toCenter = center - positions[id]!;
        disp[id] = disp[id]! + toCenter * 0.10;
      }

      // Clamp to a circular boundary instead of a rectangle.
      final maxDist = circleRadius - 36.0;
      for (final id in ids) {
        final d = disp[id]!;
        final dist = d.distance;
        if (dist > 0) {
          final capped = (d / dist) * math.min(dist, temp);
          final next = positions[id]! + capped;
          final fromCenter = next - center;
          final r = fromCenter.distance;
          if (r > maxDist && r > 0) {
            positions[id] = center + (fromCenter / r) * maxDist;
          } else {
            positions[id] = next;
          }
        }
      }
      temp = math.max(temp - cooling, 1.0);
    }

    _positions = positions;
  }

  int? _hitTestNode(Offset localPos, List<MemoryEntity> visibleEntities) {
    for (final entity in visibleEntities.reversed) {
      final id = entity.id;
      if (id == null) continue;
      final pos = _positions[id];
      if (pos == null) continue;
      if ((localPos - pos).distance <= _nodeRadius + 10) {
        return id;
      }
    }
    return null;
  }

  int? _hitTestEdge(
    Offset localPos,
    List<MemoryRelationship> visibleRelationships,
  ) {
    const threshold = 18.0;
    for (final rel in visibleRelationships) {
      final p1 = _positions[rel.subjectId];
      final p2 = _positions[rel.objectId];
      if (p1 == null || p2 == null || rel.id == null) continue;
      final dist = _distanceToSegment(localPos, p1, p2);
      if (dist <= threshold) {
        return rel.id;
      }
    }
    return null;
  }

  double _distanceToSegment(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final lenSq = ab.dx * ab.dx + ab.dy * ab.dy;
    if (lenSq == 0) return (p - a).distance;
    final t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / lenSq).clamp(
      0.0,
      1.0,
    );
    final proj = Offset(a.dx + t * ab.dx, a.dy + t * ab.dy);
    return (p - proj).distance;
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

  @override
  void dispose() {
    _transformController.dispose();
    _searchController.dispose();
    super.dispose();
  }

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
    final types = widget.entities.map((e) => e.entityType).toSet().toList()
      ..sort();
    final filtered = _filteredGraph();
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
                onChanged: (value) => setState(() => _searchQuery = value),
                decoration: InputDecoration(
                  hintText: 'Search nodes or relationships...',
                  isDense: true,
                  prefixIcon: const Icon(Icons.search, size: 18),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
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
        // Interactive graph canvas + Mermaid-style controls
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
                  child: InteractiveViewer(
                    transformationController: _transformController,
                    constrained: false,
                    boundaryMargin: const EdgeInsets.all(1200),
                    minScale: _minScale,
                    maxScale: _maxScale,
                    panEnabled: _draggingEntityId == null,
                    scaleEnabled: _draggingEntityId == null,
                    child: Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (event) {
                        final hitNode = _hitTestNode(
                          event.localPosition,
                          filtered.entities,
                        );
                        if (hitNode != null) {
                          setState(() {
                            _draggingEntityId = hitNode;
                            _selectedEntityId = hitNode;
                            _selectedRelationshipId = null;
                          });
                        }
                      },
                      onPointerMove: (event) {
                        final id = _draggingEntityId;
                        if (id == null) return;
                        setState(() {
                          _positions[id] = event.localPosition;
                        });
                      },
                      onPointerUp: (_) {
                        if (_draggingEntityId != null) {
                          setState(() => _draggingEntityId = null);
                        }
                      },
                      onPointerCancel: (_) {
                        if (_draggingEntityId != null) {
                          setState(() => _draggingEntityId = null);
                        }
                      },
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTapUp: (details) {
                          final pos = details.localPosition;
                          final hitNode = _hitTestNode(pos, filtered.entities);
                          if (hitNode != null) {
                            setState(() {
                              _selectedEntityId = hitNode;
                              _selectedRelationshipId = null;
                            });
                            return;
                          }
                          final hitEdge = _hitTestEdge(
                            pos,
                            filtered.relationships,
                          );
                          setState(() {
                            _selectedEntityId = null;
                            _selectedRelationshipId = hitEdge;
                          });
                        },
                        child: SizedBox(
                          width: _canvasSize.width,
                          height: _canvasSize.height,
                          child: CustomPaint(
                            painter: _Neo4jGraphPainter(
                              entities: filtered.entities,
                              relationships: filtered.relationships,
                              positions: _positions,
                              nodeRadius: _nodeRadius,
                              selectedEntityId: _selectedEntityId,
                              selectedRelationshipId: _selectedRelationshipId,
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
              if (selectedEntity != null)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: _NodeInspectorCard(
                    entity: selectedEntity,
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
                    onClose: () => setState(() => _selectedEntityId = null),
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
                                setState(() => _selectedRelationshipId = null);
                              }
                            },
                          ),
                          IconButton(
                            tooltip: 'Close',
                            icon: const Icon(Icons.close),
                            onPressed: () =>
                                setState(() => _selectedRelationshipId = null),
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
    required this.relationships,
    required this.positions,
    required this.nodeRadius,
    required this.selectedEntityId,
    required this.selectedRelationshipId,
    required this.isDark,
  });

  final List<MemoryEntity> entities;
  final List<MemoryRelationship> relationships;
  final Map<int, Offset> positions;
  final double nodeRadius;
  final int? selectedEntityId;
  final int? selectedRelationshipId;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final neighbors = <int>{};
    if (selectedEntityId != null) {
      neighbors.add(selectedEntityId!);
      for (final rel in relationships) {
        if (rel.subjectId == selectedEntityId) neighbors.add(rel.objectId);
        if (rel.objectId == selectedEntityId) neighbors.add(rel.subjectId);
      }
    }

    final gridPaint = Paint()
      ..color = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05);
    for (double x = 40; x < size.width; x += 48) {
      for (double y = 40; y < size.height; y += 48) {
        canvas.drawCircle(Offset(x, y), 1.4, gridPaint);
      }
    }

    for (final rel in relationships) {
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

      final delta = p2 - p1;
      final dist = delta.distance;
      if (dist < nodeRadius * 2) continue;

      final unit = delta / dist;
      final start = p1 + unit * nodeRadius;
      final end = p2 - unit * (nodeRadius + 4);

      final edgeColor = isSelected
          ? Colors.deepOrange
          : isConnected
          ? (isDark ? Colors.white : Colors.indigo)
          : (isDark ? Colors.grey.shade400 : Colors.grey.shade600);

      final edgePaint = Paint()
        ..color = edgeColor.withValues(alpha: dimmed ? 0.2 : 0.9)
        ..strokeWidth = (isSelected || isConnected) ? 2.6 : 1.7
        ..style = PaintingStyle.stroke;

      canvas.drawLine(start, end, edgePaint);

      final arrowAngle = math.atan2(unit.dy, unit.dx);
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
        Paint()..color = edgeColor.withValues(alpha: dimmed ? 0.2 : 0.95),
      );

      if (rel.predicate.trim().isNotEmpty && !dimmed) {
        final mid = Offset((start.dx + end.dx) / 2, (start.dy + end.dy) / 2);
        final tp = TextPainter(
          text: TextSpan(
            text: rel.predicate,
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
            center: mid,
            width: tp.width + 10,
            height: tp.height + 4,
          ),
          const Radius.circular(6),
        );
        canvas.drawRRect(
          bgRect,
          Paint()
            ..color = (isDark ? const Color(0xFF1E1E24) : Colors.white)
                .withValues(alpha: 0.92),
        );
        tp.paint(canvas, Offset(mid.dx - tp.width / 2, mid.dy - tp.height / 2));
      }
    }

    for (final entity in entities) {
      final id = entity.id;
      if (id == null) continue;
      final pos = positions[id];
      if (pos == null) continue;

      final isSelected = id == selectedEntityId;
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
        Paint()..color = baseColor.withValues(alpha: dimmed ? 0.28 : 1.0),
      );
      canvas.drawCircle(
        pos,
        nodeRadius,
        Paint()
          ..color = (isSelected ? Colors.white : Colors.black26)
              .withValues(alpha: dimmed ? 0.2 : 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = isSelected ? 3.2 : 1.8,
      );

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

  @override
  bool shouldRepaint(covariant _Neo4jGraphPainter oldDelegate) => true;
}

class _NodeInspectorCard extends StatelessWidget {
  const _NodeInspectorCard({
    required this.entity,
    required this.relationships,
    required this.facts,
    required this.onClose,
    required this.onAddLinkedNode,
    required this.onEditEntity,
    required this.onDeleteEntity,
    required this.onEditRelationship,
    required this.onDeleteRelationship,
  });

  final MemoryEntity entity;
  final List<MemoryRelationship> relationships;
  final List<MemoryFact> facts;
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
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      entity.entityType,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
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
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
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
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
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
