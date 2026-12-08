# kanban_flow

A Flutter kanban board whose drag and drop is driven by physics, not
tweens. Every motion is a critically damped spring, so cards never
overshoot, keep their velocity when the target changes mid-flight, and land
exactly where the ghost showed.

<img src="https://raw.githubusercontent.com/Yash-Nautiyal/employeeOS_mobile/main/packages/kanban_flow/doc/screenshots/drag.png" width="300" alt="A card lifted over a kanban column, with its ghost and the other cards making room">

## Features

- **Long-press to lift.** The card follows the finger exactly where it was
  grabbed, scaling and casting a shadow as it lifts.
- **Ghost preview.** A translucent copy shows where the card will land;
  neighbours slide aside on springs.
- **Columns and sections.** Flat columns, or columns split into groups
  ("Created by me" / "Assigned to me"), with an optional section lock.
- **Drop flight.** On release the card flies to its slot starting at the
  finger's own velocity, so there is no jerk.
- **Edge auto-scroll** on both axes, smooth from rest, frame-rate
  independent.
- **Animated data changes.** When your data changes outside a drag (a
  server rollback, a move from a menu, a re-sort), cards glide from where
  they were to where they now belong, across columns too.
- **Rules before drops.** `canMove` refuses a list during the drag: no
  ghost, no room, the card goes home.
- **Order keys.** `KanbanOrderKey` creates sortable string keys so a
  reorder persists by writing one row.

## Usage

```dart
KanbanBoard<Lane, Task>(
  columns: lanes,
  columnKey: (lane) => lane.id,
  itemKey: (task) => task.id,
  itemsOf: (lane) => lane.tasks,
  columnHeaderBuilder: (context, lane) => Text(lane.title),
  itemBuilder: (context, task) => TaskCard(task),
  onMove: (m) => setState(() {
    m.fromColumn.tasks.removeAt(m.fromIndex);
    m.toColumn.tasks.insert(m.toIndex, m.item);
  }),
)
```

The board renders your data as given. You own it and apply each move in
`onMove`, which runs once the card has landed. `toIndex` counts positions
after the removal, so the two lines above are correct even when both lists
are the same. Without `onMove`, cards always return home.

### Sections

Use `groupsOf` instead of `itemsOf`:

```dart
KanbanBoard<Lane, Task>(
  groupsOf: (lane) => [
    KanbanGroup(id: 'mine', items: lane.mine),
    KanbanGroup(id: 'assigned', items: lane.assigned),
  ],
  groupHeaderBuilder: (context, lane, group) =>
      Text('${group.id} (${group.items.length})'),
  lockGroups: true, // an item only ever enters a group with its own id
  ...
)
```

Empty groups are hidden (`hideEmptyGroups`) and appear while a card hovers
them. A hovered group's header count includes the incoming card.

### Sorted columns

Keep your lists sorted in `onMove`. The card shows its ghost where the
finger is, lands there, then glides to its sorted slot:

```dart
onMove: (m) => setState(() {
  m.fromColumn.tasks.removeAt(m.fromIndex);
  m.toColumn.tasks
    ..insert(m.toIndex, m.item)
    ..sort(byPriority);
}),
```

### Rules and server rollback

```dart
canMove: (task, toLane, toGroup) => !(toLane.isDone && task.hasOpenSubtasks),
```

If your server refuses a move later, just revert your data: the card
animates back.

## Options

| Option | Default | |
|---|---|---|
| `canMove` | null | Refuse a destination list during the drag. |
| `lockGroups` | `false` | Items only enter groups with their own id. |
| `hideEmptyGroups` | `true` | Hide empty groups unless hovered. |
| `theme` | `KanbanDragTheme()` | Lift scale and shadow, ghost and placeholder opacity, spring durations. |
| `autoScroll` | `KanbanAutoScrollConfig()` | Peak speed (1800 px/s) and edge zone; `null` turns it off. |
| `haptics` | `KanbanHaptics.standard` | Callbacks on lift, entering a list, drop; `KanbanHaptics.none`. |
| `longPressDelay` | `kLongPressTimeout` | Press time before the card lifts. |
| `trailing` | null | Widget after the last column, e.g. "Add column". |
| `controller` | own | Horizontal `ScrollController`. |
| `columnWidth`, `columnGap`, `itemGap`, `headerSpacing` | 300, 14, 16, 8 | Layout. |
| `padding`, `columnPadding`, `groupPadding`, `columnDecoration`, `itemBorderRadius` | | Layout and shape. |

## The maths

- **Springs.** Critically damped (ζ = 1), tuned by settle time T:
  ω = c/T where c solves (1 + c)e^−c = 0.001 (Newton, c ≈ 9.2335). A target
  change restarts the spring from the current position and velocity, so
  motion stays C¹-continuous.
- **Drop index.** Measured once on lift; cards then move only by
  transforms, so layout never feeds back into the index. The card swaps with
  a neighbour when its top, less half the gap, crosses that neighbour's
  compact midpoint, which makes swaps symmetric up and down. Hysteresis of
  min(8 px, 15 % of the neighbour) stops flicker.
- **Auto-scroll.** v = vMax · s(u)², s the smoothstep, u the depth into the
  edge zone: starts from rest, eases into full speed, advanced by v·dt from
  the vsync ticker.
- **Order keys.** Fractional indexing after David Greenspan: an integer
  head plus a base-62 fraction, so appends stay short.

## Example

See [`example/`](example) for a full board with sections, a section lock, a
priority-sort toggle and a simulated server rollback.
