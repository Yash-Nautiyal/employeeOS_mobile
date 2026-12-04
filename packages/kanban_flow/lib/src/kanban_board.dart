import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'math/auto_scroll.dart';
import 'math/drop_index.dart';
import 'math/spring.dart';
import 'kanban_options.dart';

/// Builds the visual for one item.
typedef KanbanItemBuilder<T> = Widget Function(BuildContext context, T item);

/// Builds the header for one column.
typedef KanbanColumnHeaderBuilder<C> = Widget Function(
    BuildContext context, C column);

/// Builds the header for one group inside a column.
typedef KanbanGroupHeaderBuilder<C, T> = Widget Function(
    BuildContext context, C column, KanbanGroup<T> group);

/// A named sub-list of items inside a column (for example "Created by me").
///
/// Items never move between groups of different [id]s unless allowed.
@immutable
class KanbanGroup<T> {
  const KanbanGroup({required this.id, required this.items});

  final Object id;
  final List<T> items;
}

/// A finished drag. Apply it to your data as:
///
///     from = lists[fromColumn][fromGroup]; to = lists[toColumn][toGroup];
///     from.removeAt(fromIndex); to.insert(toIndex, item);
///
/// [toIndex] counts positions after the removal, so the two lines above are
/// correct even when both lists are the same.
@immutable
class KanbanMove<C, T> {
  const KanbanMove({
    required this.item,
    required this.fromColumn,
    required this.fromGroup,
    required this.fromIndex,
    required this.toColumn,
    required this.toGroup,
    required this.toIndex,
  });

  final T item;
  final C fromColumn;
  final Object fromGroup;
  final int fromIndex;
  final C toColumn;
  final Object toGroup;
  final int toIndex;
}

/// A horizontally scrolling board of vertically scrolling columns.
///
/// The board renders data as given. The caller owns the data and applies
/// moves. A column holds either one flat list ([itemsOf]) or several
/// [KanbanGroup]s ([groupsOf]).
class KanbanBoard<C, T> extends StatefulWidget {
  const KanbanBoard({
    super.key,
    required this.columns,
    required this.columnKey,
    required this.itemKey,
    required this.itemBuilder,
    required this.columnHeaderBuilder,
    this.itemsOf,
    this.groupsOf,
    this.groupHeaderBuilder,
    this.trailing,
    this.hideEmptyGroups = true,
    this.columnWidth = 300,
    this.columnGap = 14,
    this.itemGap = 16,
    this.headerSpacing = 8,
    this.padding = const EdgeInsets.only(right: 14),
    this.columnPadding = const EdgeInsets.all(16),
    this.groupPadding = const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
    this.columnDecoration,
    this.controller,
    this.itemBorderRadius = const BorderRadius.all(Radius.circular(12)),
    this.onMove,
    this.lockGroups = false,
    this.canMove,
    this.theme = const KanbanDragTheme(),
    this.autoScroll = const KanbanAutoScrollConfig(),
    this.haptics = KanbanHaptics.standard,
    this.longPressDelay = kLongPressTimeout,
  }) : assert((itemsOf == null) != (groupsOf == null),
            'Pass exactly one of itemsOf or groupsOf.');

  final List<C> columns;
  final Object Function(C column) columnKey;
  final Object Function(T item) itemKey;
  final KanbanItemBuilder<T> itemBuilder;
  final KanbanColumnHeaderBuilder<C> columnHeaderBuilder;

  /// Flat list of items for a column. Mutually exclusive with [groupsOf].
  final List<T> Function(C column)? itemsOf;

  /// Grouped items for a column. Mutually exclusive with [itemsOf].
  final List<KanbanGroup<T>> Function(C column)? groupsOf;

  /// Header above each group. Only used with [groupsOf].
  final KanbanGroupHeaderBuilder<C, T>? groupHeaderBuilder;

  /// Widget placed after the last column (for example an "Add column" card).
  final Widget? trailing;

  /// Hide a group entirely while it has no items.
  final bool hideEmptyGroups;

  final double columnWidth;
  final double columnGap;

  /// Space below every item, including the last one.
  final double itemGap;

  /// Space between the column header and its content.
  final double headerSpacing;
  final EdgeInsets padding;
  final EdgeInsets columnPadding;

  /// Padding around each group's item list.
  final EdgeInsets groupPadding;
  final BoxDecoration? columnDecoration;

  /// Horizontal board scroll controller. Pass one to attach a [Scrollbar]
  /// or to drive scrolling yourself; otherwise the board owns one.
  final ScrollController? controller;

  /// Shape of the lifted card's shadow while dragging.
  final BorderRadius itemBorderRadius;

  /// Called once the dropped card has landed. Update your data here; the
  /// board shows the new order on the same frame. Without it, cards return
  /// to where they started.
  final void Function(KanbanMove<C, T> move)? onMove;

  /// Keep items inside groups of the same [KanbanGroup.id]. Dragged into
  /// another column, an item lands in that column's group with its own
  /// group's id, wherever the finger is (a hidden empty group is revealed).
  final bool lockGroups;

  /// Whether [item] may be dropped into [toGroup] of [toColumn]. Asked for
  /// every list other than the item's own while it hovers. A refused list
  /// shows no ghost and opens no room; the card waits in its own slot and
  /// returns there if released. Null allows every list.
  final bool Function(T item, C toColumn, Object toGroup)? canMove;

  /// Look and timing of the drag.
  final KanbanDragTheme theme;

  /// Edge auto-scroll while dragging. Null turns it off.
  final KanbanAutoScrollConfig? autoScroll;

  /// Haptic feedback at drag events.
  final KanbanHaptics haptics;

  /// How long a press must last before the card lifts.
  final Duration longPressDelay;

  @override
  State<KanbanBoard<C, T>> createState() => _KanbanBoardState<C, T>();
}

/// Rec. 709 luma weights: the placeholder is drawn in grayscale.
const ColorFilter _kGrayscale = ColorFilter.matrix(<double>[
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0, 0, 0, 1, 0, //
]);

/// Layout of one list, measured in the list's own coordinates. Cards move
/// only by transforms afterwards, so these numbers stay true for the whole
/// drag.
///
/// [from] is the dragged card's index when this is its own list, or null
/// for a list it is hovering ([dragged] is then the card's height).
class _ListSnapshot {
  _ListSnapshot({
    required this.box,
    required this.keys,
    required this.originalTops,
    required this.extents,
    required this.from,
    required this.dragged,
    required this.gap,
    required this.left,
  }) {
    final from = this.from;
    for (var i = 0; i < keys.length; i++) {
      if (i == from) continue;
      otherExtents.add(extents[i]);
      // Without the dragged card, everything after it moves up one slot.
      compactTops.add(originalTops[i] - (from != null && i > from ? step : 0));
    }
    // Top of the slot after the last card, for dropping at the end.
    compactTops.add(otherExtents.isNotEmpty
        ? compactTops.last + otherExtents.last + gap
        : from != null
            ? originalTops[from]
            : 0);
    midpoints = KanbanDropIndex.midpoints(otherExtents,
        start: otherExtents.isEmpty ? 0 : compactTops.first, gap: gap);
  }

  final RenderBox box;
  final List<Object> keys;
  final List<double> originalTops;
  final List<double> extents;
  final int? from;
  final double dragged;
  final double gap;

  /// Dragged card's left edge in list coordinates.
  final double left;

  final List<double> otherExtents = [];
  final List<double> compactTops = [];
  late final List<double> midpoints;

  /// Room one card takes in a list: its height plus the gap below it.
  double get step => dragged + gap;

  /// Whether [box] is laid out on screen. A kept-alive column scrolled out
  /// of view stays attached but paints with a zero transform.
  bool get isLive {
    if (!box.attached || !box.hasSize) return false;
    return box.getTransformTo(null).determinant() != 0;
  }

  /// Ghost offset from the dragged card's original top when inserted at k.
  double ghostOffset(int k) => compactTops[k] - originalTops[from!];
}

/// One in-progress drag. Pointer moves only touch [pointer] and the
/// per-card springs, so they rarely rebuild the board (only when the
/// destination list changes).
class _DragSession<C, T> {
  _DragSession({
    required this.item,
    required this.key,
    required this.size,
    required this.grab,
    required this.overlay,
    required this.list,
    required this.column,
    required this.columnId,
    required this.group,
    required Offset pointer,
  })  : pointer = ValueNotifier(pointer),
        dest = list,
        destColumn = column,
        destColumnId = columnId,
        destGroup = group,
        target = list.from!;

  final T item;
  final Object key;
  final Size size;

  /// Grab point inside the card; kept fixed under the finger.
  final Offset grab;
  final RenderBox overlay;

  /// The card's own list.
  final _ListSnapshot list;
  final C column;
  final Object columnId;
  final Object group;
  final ValueNotifier<Offset> pointer;

  /// List the card will drop into. Null while a newly entered list waits
  /// for its first layout to be measured.
  _ListSnapshot? dest;
  C destColumn;
  Object destColumnId;
  Object destGroup;

  bool get atHome => destColumnId == columnId && destGroup == group;

  /// The finger is over a list [KanbanBoard.canMove] refused.
  bool blocked = false;

  /// Top of the ghost in a hovered (foreign) list, in its coordinates.
  AnimationController? ghostTop;

  /// True once released: the card is flying to its slot, input is ignored.
  bool dropping = false;

  /// x/y controllers of the drop flight; disposed with the session.
  final List<AnimationController> flight = [];

  /// Insertion index in [dest] without the dragged card.
  int target;
  OverlayEntry? entry;
}

class _KanbanBoardState<C, T> extends State<KanbanBoard<C, T>>
    with TickerProviderStateMixin
    implements _FlipHost {
  ScrollController? _ownScroll;
  ScrollController get _boardScroll =>
      widget.controller ?? (_ownScroll ??= ScrollController());

  /// Lift progress t: 0 resting, 1 fully lifted. Spring driven.
  late final AnimationController _lift = AnimationController.unbounded(
    vsync: this,
  );
  _DragSession<C, T>? _drag;

  /// Vertical offset (px) of each card while a drag is active, keyed by item
  /// key. The dragged card's entry moves its ghost.
  final Map<Object, AnimationController> _shifts = {};

  /// Height of the room opened at the end of a hovered list, keyed by
  /// (column key, group id). It makes the list grow by one card so the
  /// cards pushed down never overlap what follows.
  final Map<(Object, Object), AnimationController> _spacers = {};

  /// Vertical scroll controller of each column's list, keyed by column key.
  final Map<Object, ScrollController> _columnScrolls = {};
  final Map<Object, BuildContext> _columnViewports = {};

  /// Drives edge auto-scroll once per vsync while a drag is live.
  late final Ticker _autoScroll = createTicker(_autoScrollTick);
  Duration _lastTick = Duration.zero;

  /// Latest build contexts, for measuring.
  final Map<Object, BuildContext> _itemContexts = {};
  final Map<(Object, Object), BuildContext> _listContexts = {};

  // ── FLIP: cards glide from where they were to where new data puts them
  // (server rollback, side-menu moves, any external reorder). ───────────

  final Map<Object, _RenderFlip> _flipBoxes = {};

  /// Visual top-left of every card just before the new data is laid out.
  final Map<Object, Offset> _flipBefore = {};
  final Map<Object, Object> _flipBeforeColumn = {};

  /// Running in-place flips: spring t (1 → 0) and the offset at t = 1.
  final Map<Object, (AnimationController, Offset)> _flips = {};

  /// Cards that changed column: drawn in the overlay while they fly, since
  /// the column viewports would clip them.
  final Map<Object, Offset> _pendingFlights = {};
  final Map<Object, _Flight> _flights = {};

  /// Set while a drop applies its own move: [_flipBefore] already holds
  /// where each card is seen (shifts included), so the update must not
  /// re-measure. A caller that inserts at toIndex sees nothing move; one
  /// that re-sorts sees the card glide from where it landed to its slot.
  bool _flipPrimed = false;

  bool _isLive(RenderBox b) =>
      b.attached && b.hasSize && b.getTransformTo(null).determinant() != 0;

  Offset? _visualTopLeft(Object id, _RenderFlip box) {
    final f = _flights[id];
    if (f != null) return Offset(f.x.value, f.y.value);
    if (!_isLive(box)) return null;
    return box.localToGlobal(Offset.zero) + (_flipOffsetNow(id) ?? Offset.zero);
  }

  Offset? _flipOffsetNow(Object id) {
    final f = _flips[id];
    return f == null ? null : f.$2 * f.$1.value;
  }

  /// Records where every card is seen at the end of a drop: its layout
  /// position plus its drag shift, and the landing slot for the dropped
  /// card, which now belongs to the drop column.
  void _primeFlipFromDrop(_DragSession<C, T> s, Offset slot) {
    _flipBefore.clear();
    _flipBeforeColumn.clear();
    _flipBoxes.forEach((id, box) {
      if (id == s.key) {
        _flipBefore[id] = slot;
        _flipBeforeColumn[id] = s.destColumnId;
        return;
      }
      final p = _visualTopLeft(id, box);
      if (p == null) return;
      _flipBefore[id] = p + Offset(0, _shifts[id]?.value ?? 0);
      _flipBeforeColumn[id] = box.column;
    });
    _flipPrimed = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _flipPrimed = false;
      _flipBefore.clear();
      _flipBeforeColumn.clear();
    });
  }

  @override
  void didUpdateWidget(KanbanBoard<C, T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSprings();
    if (_flipPrimed) {
      _flipPrimed = false;
      for (final b in _flipBoxes.values) {
        b.markNeedsPaint();
      }
      return;
    }
    if (_drag != null) return; // the drag snapshot owns positions
    // The old layout is still on screen: record where every card is seen.
    _flipBefore.clear();
    _flipBeforeColumn.clear();
    _flipBoxes.forEach((id, box) {
      final p = _visualTopLeft(id, box);
      if (p == null) return;
      _flipBefore[id] = p;
      _flipBeforeColumn[id] = box.column;
      // Force a paint even if only an ancestor moved, so every card
      // compares its new position this frame.
      box.markNeedsPaint();
    });
    if (_flipBefore.isEmpty) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _flipBefore.clear(); // cards not laid out this frame do not animate
      _flipBeforeColumn.clear();
      if (mounted) _launchFlights();
    });
  }

  @override
  void attachFlip(Object id, _RenderFlip box) => _flipBoxes[id] = box;

  @override
  void detachFlip(Object id, _RenderFlip box) {
    if (_flipBoxes[id] == box) _flipBoxes.remove(id);
  }

  /// Called from paint, after layout: the new position is final but not yet
  /// on screen, so starting the inverse offset here never shows a jump.
  @override
  Offset? flipOffset(Object id, Object column, Offset now) {
    final before = _flipBefore.remove(id);
    final beforeColumn = _flipBeforeColumn.remove(id);
    if (before != null && (before - now).distance > 0.5) {
      final running = _flights.remove(id);
      if (running != null) {
        // Overlay changes are not allowed during paint.
        SchedulerBinding.instance
            .addPostFrameCallback((_) => running.dispose());
      }
      _flips.remove(id)?.$1.dispose();
      if (beforeColumn != column) {
        _pendingFlights[id] = before;
      } else {
        _startFlip(id, before - now);
      }
    }
    if (_pendingFlights.containsKey(id) || _flights.containsKey(id)) {
      return null; // drawn by its overlay flight
    }
    return _flipOffsetNow(id) ?? Offset.zero;
  }

  void _startFlip(Object id, Offset delta) {
    // Value 1 without notifying: safe to create during paint.
    final c = AnimationController.unbounded(vsync: this, value: 1);
    c.addListener(() => _flipBoxes[id]?.markNeedsPaint());
    _flips[id] = (c, delta);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (_flips[id]?.$1 != c) return;
      c
          .animateWith(SpringSimulation(_settleSpring, 1, 0, 0))
          .whenCompleteOrCancel(() {
        if (_flips[id]?.$1 != c) return;
        _flips.remove(id);
        c.dispose();
        _flipBoxes[id]?.markNeedsPaint();
      });
    });
  }

  /// Flies cards that changed column through the overlay, on the settle
  /// spring, from where they were seen to their new slot.
  void _launchFlights() {
    if (_pendingFlights.isEmpty) return;
    final pending = Map.of(_pendingFlights);
    _pendingFlights.clear();
    final items = <Object, T>{
      for (final c in widget.columns)
        for (final g in _groups(c))
          for (final i in g.items) widget.itemKey(i): i,
    };
    final overlayState = Overlay.of(context);
    final overlay = overlayState.context.findRenderObject();
    pending.forEach((id, from) {
      final box = _flipBoxes[id];
      final item = items[id];
      if (box == null ||
          item == null ||
          overlay is! RenderBox ||
          !_isLive(box)) {
        box?.markNeedsPaint(); // no visible slot: just appear there
        return;
      }
      final to = box.localToGlobal(Offset.zero);
      final x = AnimationController.unbounded(vsync: this, value: from.dx);
      final y = AnimationController.unbounded(vsync: this, value: from.dy);
      final width = box.size.width;
      final flight = _Flight(x, y);
      flight.entry = OverlayEntry(
        builder: (_) => AnimatedBuilder(
          animation: Listenable.merge([x, y]),
          builder: (_, child) {
            final p = overlay.globalToLocal(Offset(x.value, y.value));
            return Positioned(
                left: p.dx, top: p.dy, width: width, child: child!);
          },
          child: IgnorePointer(child: widget.itemBuilder(context, item)),
        ),
      );
      overlayState.insert(flight.entry!);
      _flights[id] = flight;
      Future.wait([
        x
            .animateWith(SpringSimulation(_settleSpring, from.dx, to.dx, 0))
            .orCancel,
        y
            .animateWith(SpringSimulation(_settleSpring, from.dy, to.dy, 0))
            .orCancel,
      ]).then((_) {
        if (_flights[id] != flight) return;
        _flights.remove(id);
        flight.dispose();
        _flipBoxes[id]?.markNeedsPaint();
      }, onError: (_) {});
    });
  }

  @override
  void dispose() {
    for (final f in _flips.values) {
      f.$1.dispose();
    }
    for (final f in _flights.values) {
      f.dispose();
    }
    _endDrag();
    _autoScroll.dispose();
    for (final c in _columnScrolls.values) {
      c.dispose();
    }
    _lift.dispose();
    _ownScroll?.dispose();
    super.dispose();
  }

  // Springs from the theme, rebuilt only when its durations change.
  late SpringDescription _liftSpring, _displaceSpring, _settleSpring;
  KanbanDragTheme? _springTheme;

  void _syncSprings() {
    final t = widget.theme;
    final old = _springTheme;
    if (old != null &&
        old.liftDuration == t.liftDuration &&
        old.displaceDuration == t.displaceDuration &&
        old.settleDuration == t.settleDuration) {
      return;
    }
    _springTheme = t;
    _liftSpring = KanbanSpring.critical(t.liftDuration);
    _displaceSpring = KanbanSpring.critical(t.displaceDuration);
    _settleSpring = KanbanSpring.critical(t.settleDuration);
  }

  @override
  void initState() {
    super.initState();
    _syncSprings();
  }

  /// Springs [c] from where it is, at its current velocity, toward [goal].
  void _springTo(AnimationController c, double goal,
      [SpringDescription? spring]) {
    if (goal == c.value && c.velocity == 0) return;
    c.animateWith(
        SpringSimulation(spring ?? _displaceSpring, c.value, goal, c.velocity));
  }

  /// Measures a rendered list. [from] is the dragged card's index in it,
  /// or null for a list it is hovering. Null if not laid out yet.
  _ListSnapshot? _measure(Object columnId, KanbanGroup<T> group,
      {required int? from, required double dragged, required double left}) {
    final listBox = _renderOf(_listContexts[(columnId, group.id)]);
    if (listBox is! RenderBox || !listBox.hasSize || !listBox.attached) {
      return null;
    }
    final keys = [for (final i in group.items) widget.itemKey(i)];
    final tops = <double>[];
    final extents = <double>[];
    for (final k in keys) {
      final b = _renderOf(_itemContexts[k]);
      if (b is! RenderBox || !b.hasSize) return null;
      // The item's box sits outside its shift transform, so this is the
      // resting position even while the card is moving.
      tops.add(b.localToGlobal(Offset.zero, ancestor: listBox).dy);
      extents.add(b.size.height);
    }
    return _ListSnapshot(
      box: listBox,
      keys: keys,
      originalTops: tops,
      extents: extents,
      from: from,
      dragged: dragged,
      gap: widget.itemGap,
      left: left,
    );
  }

  void _startDrag(BuildContext itemContext, C column, KanbanGroup<T> group,
      T item, Offset globalPosition) {
    final box = itemContext.findRenderObject();
    final overlayState = Overlay.of(context);
    final overlay = overlayState.context.findRenderObject();
    final columnId = widget.columnKey(column);
    final listBox = _renderOf(_listContexts[(columnId, group.id)]);
    if (box is! RenderBox ||
        overlay is! RenderBox ||
        listBox is! RenderBox ||
        _drag != null) {
      return;
    }
    final key = widget.itemKey(item);
    final list = _measure(columnId, group,
        from: group.items.indexOf(item),
        dragged: box.size.height,
        left: box.localToGlobal(Offset.zero, ancestor: listBox).dx);
    if (list == null) return;
    final session = _DragSession<C, T>(
      item: item,
      key: key,
      size: box.size,
      grab: box.globalToLocal(globalPosition),
      overlay: overlay,
      list: list,
      column: column,
      columnId: columnId,
      group: group.id,
      pointer: globalPosition,
    );
    for (final k in list.keys) {
      _shifts[k] = AnimationController.unbounded(vsync: this);
    }
    session.entry = OverlayEntry(builder: (_) => _buildFloating(session));
    overlayState.insert(session.entry!);
    setState(() => _drag = session);
    _lastTick = Duration.zero;
    _autoScroll.start();
    widget.haptics.onLift?.call();
    _springTo(_lift, 1, _liftSpring);
  }

  void _moveDrag(Offset globalPosition) {
    final s = _drag;
    if (s == null || s.dropping) return;
    s.pointer.value = globalPosition;
    _chooseDest(s, globalPosition);
    if (s.blocked) return;
    if (s.dest == null) _measureDest(s);
    final d = s.dest;
    if (d == null || !d.isLive) return; // keep the last target
    final k = _resolve(s, d, current: s.target);
    if (k == s.target) return;
    s.target = k;
    _retarget(s);
  }

  /// Insertion index in [d] for the finger's position.
  ///
  /// The dragged top (unscaled; scale pivots on the grab point, so the
  /// finger-to-top distance is unchanged) swaps with card k symmetrically
  /// when it crosses compactTop_k + (extent_k + gap)/2, i.e. when
  /// top − gap/2 crosses mid_k.
  int _resolve(_DragSession<C, T> s, _ListSnapshot d, {int? current}) {
    final top = d.box.globalToLocal(s.pointer.value).dy - s.grab.dy;
    return KanbanDropIndex.resolve(
      y: top - d.gap / 2,
      midpoints: d.midpoints,
      extents: d.otherExtents,
      current: current,
    );
  }

  /// Render object of a context that is still in the tree. Cached contexts
  /// go stale when their card or list is rebuilt elsewhere.
  RenderObject? _renderOf(BuildContext? c) =>
      c != null && c.mounted ? c.findRenderObject() : null;

  /// Box of a laid-out, on-screen render object, or null.
  RenderBox? _liveBox(BuildContext? ctx) {
    if (ctx == null || !ctx.mounted) return null;
    final b = ctx.findRenderObject();
    if (b is! RenderBox || !b.attached || !b.hasSize) return null;
    if (b.getTransformTo(null).determinant() == 0) return null;
    return b;
  }

  /// Distance from [v] to the interval [a, b] (0 inside it).
  static double _gapTo(double v, double a, double b) =>
      v < a ? a - v : (v > b ? v - b : 0);

  /// Picks the list under the finger: the nearest on-screen column by x,
  /// then, with [KanbanBoard.lockGroups], the group of the card's own id,
  /// otherwise the nearest visible group by y.
  void _chooseDest(_DragSession<C, T> s, Offset p) {
    C? column;
    var best = double.infinity;
    for (final c in widget.columns) {
      final b = _liveBox(_columnViewports[widget.columnKey(c)]);
      if (b == null) continue;
      final x = b.localToGlobal(Offset.zero).dx;
      final d = _gapTo(p.dx, x, x + b.size.width);
      if (d < best) {
        best = d;
        column = c;
      }
    }
    if (column == null) return;
    final columnId = widget.columnKey(column);
    final groups = _groups(column);
    Object? groupId;
    if (widget.lockGroups) {
      // Section lock: never another group's id, even under the finger.
      if (groups.any((g) => g.id == s.group)) groupId = s.group;
    } else {
      var bestY = double.infinity;
      for (final g in groups) {
        final b = _liveBox(_listContexts[(columnId, g.id)]);
        if (b == null || !_isShown(column, g)) continue;
        final y = b.localToGlobal(Offset.zero).dy;
        final d = _gapTo(p.dy, y, y + b.size.height);
        if (d < bestY) {
          bestY = d;
          groupId = g.id;
        }
      }
      // An empty column shows no group: use the card's own, else the first.
      groupId ??= groups.any((g) => g.id == s.group)
          ? s.group
          : (groups.isEmpty ? null : groups.first.id);
    }
    if (groupId == null) return;
    final own = columnId == s.columnId && groupId == s.group;
    if (!own && !(widget.canMove?.call(s.item, column, groupId) ?? true)) {
      // Refused: the card waits in its own slot until the finger leaves.
      if (!s.blocked) {
        s.blocked = true;
        if (!s.atHome) _setDest(s, s.column, s.columnId, s.group);
        s.target = s.list.from!;
        _retarget(s);
      }
      return;
    }
    s.blocked = false;
    if (columnId == s.destColumnId && groupId == s.destGroup) return;
    _setDest(s, column, columnId, groupId);
  }

  /// Switches the drop list. The old hovered list closes its room; the new
  /// one is revealed and measured after its next layout.
  void _setDest(_DragSession<C, T> s, C column, Object columnId, Object gid) {
    _relaxForeign(s);
    s.destColumn = column;
    s.destColumnId = columnId;
    s.destGroup = gid;
    if (s.atHome) {
      s.dest = s.list;
      if (s.list.isLive) s.target = _resolve(s, s.list);
    } else {
      s.dest = null;
      final group = _groups(column).firstWhere((g) => g.id == gid);
      for (final i in group.items) {
        _shifts.putIfAbsent(widget.itemKey(i),
            () => AnimationController.unbounded(vsync: this));
      }
      _spacers.putIfAbsent(
          (columnId, gid), () => AnimationController.unbounded(vsync: this));
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (_drag == s && !s.dropping && s.dest == null) _measureDest(s);
      });
    }
    widget.haptics.onEnterList?.call();
    _retarget(s);
    setState(() {}); // reveal, ghost/placeholder swap, header counts
  }

  /// Springs the cards and room of the list being left back to rest.
  void _relaxForeign(_DragSession<C, T> s) {
    if (s.atHome) return;
    final room = _spacers[(s.destColumnId, s.destGroup)];
    if (room != null) _springTo(room, 0);
    for (final g in _groups(s.destColumn)) {
      if (g.id != s.destGroup) continue;
      for (final i in g.items) {
        final c = _shifts[widget.itemKey(i)];
        if (c != null) _springTo(c, 0);
      }
    }
    s.ghostTop?.dispose();
    s.ghostTop = null;
  }

  /// Measures a newly entered foreign list once it is laid out.
  void _measureDest(_DragSession<C, T> s) {
    if (s.atHome) return;
    final group =
        _groups(s.destColumn).where((g) => g.id == s.destGroup).firstOrNull;
    if (group == null) return;
    final d = _measure(s.destColumnId, group,
        from: null, dragged: s.size.height, left: s.list.left);
    if (d == null || !d.isLive) return;
    s.dest = d;
    s.target = _resolve(s, d);
    s.ghostTop = AnimationController.unbounded(
        vsync: this, value: d.compactTops[s.target]);
    _retarget(s);
    setState(() {}); // show the ghost
  }

  /// Springs every card toward its slot for the current target. Each spring
  /// starts from its current position and velocity, so a change of target
  /// mid-flight bends the motion instead of restarting it.
  void _retarget(_DragSession<C, T> s) {
    final l = s.list;
    final home = s.atHome;
    for (var i = 0; i < l.keys.length; i++) {
      final c = _shifts[l.keys[i]];
      if (c == null) continue;
      // Away from home the source keeps its gap (grey placeholder).
      final goal = !home
          ? 0.0
          : i == l.from
              ? l.ghostOffset(s.target)
              : KanbanDropIndex.slotShift(
                      index: i, from: l.from, to: s.target) *
                  l.step;
      _springTo(c, goal);
    }
    final d = s.dest;
    if (home || d == null) return;
    for (var i = 0; i < d.keys.length; i++) {
      final c = _shifts[d.keys[i]];
      if (c == null) continue;
      _springTo(c, KanbanDropIndex.slotShift(index: i, to: s.target) * d.step);
    }
    final ghost = s.ghostTop;
    if (ghost != null) _springTo(ghost, d.compactTops[s.target]);
    final room = _spacers[(s.destColumnId, s.destGroup)];
    if (room != null) _springTo(room, d.step);
  }

  /// Release: fly the card from where the finger let go to its slot.
  ///
  /// x and y each follow the settle spring, starting at the finger's release
  /// velocity, so position and velocity are both continuous at release (no
  /// visible jerk). The lift (scale, shadow) relaxes to 0 on the same spring,
  /// so the card lands flat exactly as it reaches the ghost.
  Future<void> _dropDrag(Offset releaseVelocity) async {
    final s = _drag;
    if (s == null || s.dropping) return;
    _autoScroll.stop();
    // Return home when nobody applies the move or the hovered list has no
    // measured slot yet.
    if (!s.atHome &&
        (widget.onMove == null || s.dest == null || !s.dest!.isLive)) {
      _setDest(s, s.column, s.columnId, s.group);
    }
    if (s.atHome && widget.onMove == null && s.target != s.list.from) {
      s.target = s.list.from!;
      _retarget(s);
    }
    s.dropping = true;
    final d = s.dest!;
    // shortcut: drop list scrolled off screen, so there is no slot to fly
    // to; the card reappears where it started.
    if (!d.isLive) {
      _endDrag();
      return;
    }
    final l = s.list;
    if (!s.atHome) {
      // Close the source gap while the card flies, so nothing jumps when
      // the data moves it out on landing.
      for (var i = l.from! + 1; i < l.keys.length; i++) {
        final c = _shifts[l.keys[i]];
        if (c != null) _springTo(c, -l.step, _settleSpring);
      }
      setState(() {}); // hide the placeholder
    }
    final slot = d.box.localToGlobal(Offset(d.left, d.compactTops[s.target]));
    final start = s.pointer.value - s.grab;
    final x = AnimationController.unbounded(vsync: this, value: start.dx);
    final y = AnimationController.unbounded(vsync: this, value: start.dy);
    s.flight.addAll([x, y]);
    void follow() => s.pointer.value = Offset(x.value, y.value) + s.grab;
    x.addListener(follow);
    y.addListener(follow);
    _springTo(_lift, 0, _settleSpring);
    await Future.wait([
      x
          .animateWith(SpringSimulation(
              _settleSpring, start.dx, slot.dx, releaseVelocity.dx))
          .orCancel,
      y
          .animateWith(SpringSimulation(
              _settleSpring, start.dy, slot.dy, releaseVelocity.dy))
          .orCancel,
    ]).catchError((_) => <void>[]);
    if (!mounted || _drag != s) return;
    final onMove = widget.onMove;
    if (onMove != null && !(s.atHome && s.target == l.from)) {
      widget.haptics.onDrop?.call();
      _primeFlipFromDrop(s, slot);
      onMove(KanbanMove<C, T>(
        item: s.item,
        fromColumn: s.column,
        fromGroup: s.group,
        fromIndex: l.from!,
        toColumn: s.destColumn,
        toGroup: s.destGroup,
        toIndex: s.target,
      ));
    }
    _endDrag();
  }

  /// One vsync frame of edge auto-scroll, on both axes.
  ///
  /// Offset advances by v · dt with dt from the ticker, so speed is the same
  /// at any refresh rate. Content moved under a still finger, so the drop
  /// list and index are re-resolved afterwards (snapshots are in list
  /// coordinates, which scrolling does not change).
  void _autoScrollTick(Duration elapsed) {
    final s = _drag;
    if (s == null || s.dropping) return;
    final dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    if (dt <= 0) return;
    final pointer = s.pointer.value;
    var moved =
        _scrollAlong(_boardScroll, context, pointer, Axis.horizontal, dt);
    final columnScroll = _columnScrolls[s.destColumnId];
    final viewport = _columnViewports[s.destColumnId];
    if (columnScroll != null && viewport != null && viewport.mounted) {
      moved |= _scrollAlong(columnScroll, viewport, pointer, Axis.vertical, dt);
    }
    if (moved) _moveDrag(pointer);
  }

  bool _scrollAlong(ScrollController c, BuildContext viewport, Offset pointer,
      Axis axis, double dt) {
    final config = widget.autoScroll;
    final box = viewport.findRenderObject();
    if (config == null || !c.hasClients || box is! RenderBox || !box.hasSize) {
      return false;
    }
    final local = box.globalToLocal(pointer);
    final horizontal = axis == Axis.horizontal;
    final v = KanbanAutoScroll.velocity(
      horizontal ? local.dx : local.dy,
      horizontal ? box.size.width : box.size.height,
      maxSpeed: config.maxSpeed,
      edge: config.edgeExtent,
    );
    if (v == 0) return false;
    final pos = c.position;
    final next = KanbanAutoScroll.step(
      offset: pos.pixels,
      velocity: v,
      dtSeconds: dt,
      minExtent: pos.minScrollExtent,
      maxExtent: pos.maxScrollExtent,
    );
    if (next == pos.pixels) return false;
    c.jumpTo(next);
    return true;
  }

  void _endDrag() {
    final session = _drag;
    if (session == null) return;
    _autoScroll.stop();
    session.entry?.remove();
    for (final c in session.flight) {
      c.dispose();
    }
    session.ghostTop?.dispose();
    session.pointer.dispose();
    for (final c in [..._shifts.values, ..._spacers.values]) {
      c.dispose();
    }
    _shifts.clear();
    _spacers.clear();
    _drag = null;
    _lift.value = 0;
    if (mounted) setState(() {});
  }

  /// The card under the finger. Its top-left is pointer − grab, so the grab
  /// point never moves relative to the finger. Scale pivots on the grab
  /// point for the same reason.
  Widget _buildFloating(_DragSession<C, T> s) {
    final pivot = Alignment(
      s.grab.dx / s.size.width * 2 - 1,
      s.grab.dy / s.size.height * 2 - 1,
    );
    return AnimatedBuilder(
      animation: Listenable.merge([s.pointer, _lift]),
      builder: (context, child) {
        final t = _lift.value.clamp(0.0, 1.0);
        final topLeft = s.overlay.globalToLocal(s.pointer.value - s.grab);
        final theme = widget.theme;
        final scale = 1 + (theme.liftScale - 1) * t;
        final shadow = theme.liftShadow;
        return Positioned(
          left: topLeft.dx,
          top: topLeft.dy,
          width: s.size.width,
          height: s.size.height,
          child: IgnorePointer(
            child: Transform(
              alignment: pivot,
              transform: Matrix4.diagonal3Values(scale, scale, 1),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: widget.itemBorderRadius,
                  boxShadow: [
                    // Grows in with the lift: geometry and alpha scale by t.
                    if (shadow != null)
                      BoxShadow(
                        color: Color.lerp(
                            shadow.color.withAlpha(0), shadow.color, t)!,
                        blurRadius: shadow.blurRadius * t,
                        spreadRadius: shadow.spreadRadius * t,
                        offset: shadow.offset * t,
                      ),
                  ],
                ),
                child: child,
              ),
            ),
          ),
        );
      },
      child: widget.itemBuilder(context, s.item),
    );
  }

  List<KanbanGroup<T>> _groups(C column) =>
      widget.groupsOf?.call(column) ??
      [
        KanbanGroup<T>(id: const _SingleGroup(), items: widget.itemsOf!(column))
      ];

  /// Whether [group] is the list a card from elsewhere is hovering.
  bool _isForeignDest(C column, KanbanGroup<T> group) {
    final s = _drag;
    return s != null &&
        !s.atHome &&
        s.destColumnId == widget.columnKey(column) &&
        s.destGroup == group.id;
  }

  bool _isShown(C column, KanbanGroup<T> group) =>
      !(widget.hideEmptyGroups && group.items.isEmpty) ||
      _isForeignDest(column, group);

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final count = w.columns.length + (w.trailing == null ? 0 : 1);
    return ListView.separated(
      controller: _boardScroll,
      scrollDirection: Axis.horizontal,
      padding: w.padding,
      itemCount: count,
      separatorBuilder: (_, __) => SizedBox(width: w.columnGap),
      itemBuilder: (context, ci) {
        if (ci == w.columns.length) return w.trailing!;
        final column = w.columns[ci];
        final columnId = w.columnKey(column);
        // Keep the drag source and drop columns mounted while auto-scroll
        // carries them off screen; otherwise their gestures and measured
        // layouts are destroyed.
        return _KeepAlive(
            key: ValueKey(columnId),
            keepAlive: _drag != null &&
                (_drag!.columnId == columnId ||
                    _drag!.destColumnId == columnId),
            child: SizedBox(
              width: w.columnWidth,
              child: DecoratedBox(
                decoration: w.columnDecoration ?? const BoxDecoration(),
                child: Padding(
                  padding: w.columnPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      w.columnHeaderBuilder(context, column),
                      SizedBox(height: w.headerSpacing),
                      Expanded(
                        child: Builder(builder: (viewport) {
                          _columnViewports[columnId] = viewport;
                          return ListView(
                            controller: _columnScrolls.putIfAbsent(
                                columnId, ScrollController.new),
                            padding: EdgeInsets.zero,
                            children: [
                              for (final g in _groups(column))
                                if (_isShown(column, g))
                                  _buildGroup(context, column, g),
                            ],
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              ),
            ));
      },
    );
  }

  Widget _buildGroup(BuildContext context, C column, KanbanGroup<T> group) {
    final w = widget;
    final columnId = w.columnKey(column);
    final s = _drag;
    final hovered = _isForeignDest(column, group);
    final ghostTop = hovered ? s!.ghostTop : null;
    final room = _spacers[(columnId, group.id)];
    return Column(
      key: ValueKey(group.id),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (w.groupHeaderBuilder != null)
          // A hovered group counts the incoming card, like the app header.
          w.groupHeaderBuilder!(
              context,
              column,
              hovered
                  ? KanbanGroup<T>(
                      id: group.id, items: [...group.items, s!.item])
                  : group),
        Padding(
          padding: w.groupPadding,
          child: Builder(builder: (listContext) {
            _listContexts[(columnId, group.id)] = listContext;
            // Always a Stack, so items keep their elements when the ghost
            // comes and goes.
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final item in group.items)
                      Padding(
                        key: ValueKey(w.itemKey(item)),
                        padding: EdgeInsets.only(bottom: w.itemGap),
                        child: _buildItem(column, group, item),
                      ),
                    if (room != null)
                      AnimatedBuilder(
                        animation: room,
                        builder: (_, __) => SizedBox(
                            height: room.value.clamp(0, double.infinity)),
                      ),
                  ],
                ),
                if (ghostTop != null)
                  AnimatedBuilder(
                    animation: ghostTop,
                    builder: (_, child) => Positioned(
                      top: ghostTop.value,
                      left: s.list.left,
                      width: s.size.width,
                      child: child!,
                    ),
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: w.theme.ghostOpacity,
                        child: w.itemBuilder(context, s!.item),
                      ),
                    ),
                  ),
              ],
            );
          }),
        ),
      ],
    );
  }

  Widget _buildItem(C column, KanbanGroup<T> group, T item) {
    final key = widget.itemKey(item);
    final s = _drag;
    final isDragged = s?.key == key;
    final shift = _shifts[key];
    return Builder(builder: (itemContext) {
      _itemContexts[key] = itemContext;
      Widget card = widget.itemBuilder(itemContext, item);
      if (isDragged) {
        card = s!.atHome
            // Its own slot becomes the ghost marking the drop spot.
            ? Opacity(opacity: widget.theme.ghostOpacity, child: card)
            // Hovering elsewhere: a placeholder holds the gap, and vanishes
            // once the card is released there.
            : Opacity(
                opacity: s.dropping ? 0 : widget.theme.placeholderOpacity,
                child: widget.theme.placeholderGrayscale
                    ? ColorFiltered(colorFilter: _kGrayscale, child: card)
                    : card,
              );
      }
      if (shift != null) {
        card = AnimatedBuilder(
          animation: shift,
          builder: (_, child) =>
              Transform.translate(offset: Offset(0, shift.value), child: child),
          child: card,
        );
      }
      return RawGestureDetector(
        gestures: {
          LongPressGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
            () => LongPressGestureRecognizer(
                duration: widget.longPressDelay, debugOwner: this),
            (r) {
              r.onLongPressStart = (d) => _startDrag(
                  itemContext, column, group, item, d.globalPosition);
              r.onLongPressMoveUpdate = (d) => _moveDrag(d.globalPosition);
              r.onLongPressEnd = (d) => _dropDrag(d.velocity.pixelsPerSecond);
              r.onLongPressCancel = _endDrag;
            },
          ),
        },
        child: _Flip(
            id: key, column: widget.columnKey(column), host: this, child: card),
      );
    });
  }
}

/// Group id used when a column is a flat list.
class _SingleGroup {
  const _SingleGroup();
}

class _KeepAlive extends StatefulWidget {
  const _KeepAlive({super.key, required this.keepAlive, required this.child});
  final bool keepAlive;
  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => widget.keepAlive;

  @override
  void didUpdateWidget(_KeepAlive old) {
    super.didUpdateWidget(old);
    if (old.keepAlive != widget.keepAlive) updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _Flight {
  _Flight(this.x, this.y);
  final AnimationController x;
  final AnimationController y;
  OverlayEntry? entry;

  void dispose() {
    entry?.remove();
    x.dispose();
    y.dispose();
  }
}

abstract interface class _FlipHost {
  void attachFlip(Object id, _RenderFlip box);
  void detachFlip(Object id, _RenderFlip box);

  /// Paint offset for card [id] now laid out at [now] (global), or null to
  /// skip painting it.
  Offset? flipOffset(Object id, Object column, Offset now);
}

/// Paints its card shifted by the host's FLIP offset. The offset is decided
/// in paint, after layout, so a card never shows one frame at its new spot.
class _Flip extends SingleChildRenderObjectWidget {
  const _Flip({
    required this.id,
    required this.column,
    required this.host,
    super.child,
  });

  final Object id;
  final Object column;
  final _FlipHost host;

  @override
  _RenderFlip createRenderObject(BuildContext context) =>
      _RenderFlip(id, column, host);

  @override
  void updateRenderObject(BuildContext context, _RenderFlip renderObject) {
    renderObject
      ..host = host
      ..column = column
      ..id = id;
  }
}

class _RenderFlip extends RenderProxyBox {
  _RenderFlip(this._id, this.column, this.host);

  Object _id;
  Object column;
  _FlipHost host;

  set id(Object value) {
    if (value == _id) return;
    if (attached) host.detachFlip(_id, this);
    _id = value;
    if (attached) host.attachFlip(_id, this);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    host.attachFlip(_id, this);
  }

  @override
  void detach() {
    host.detachFlip(_id, this);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final o = host.flipOffset(_id, column, localToGlobal(Offset.zero));
    if (o == null) return;
    context.paintChild(child, offset + o);
  }
}
