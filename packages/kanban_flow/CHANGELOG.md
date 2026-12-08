## 0.1.0

* Initial release.
* `KanbanBoard`: long-press drag with lift, ghost preview and spring-driven
  room-making; drop flight from the finger's release velocity.
* Flat columns (`itemsOf`) or grouped columns (`groupsOf`), with
  `lockGroups` and `hideEmptyGroups`.
* Cross-column moves with edge auto-scroll on both axes.
* Animated external data changes (rollback, menu moves, re-sorts), across
  columns through the overlay.
* Options: `canMove`, `theme` (`KanbanDragTheme`), `autoScroll`
  (`KanbanAutoScrollConfig`), `haptics` (`KanbanHaptics`),
  `longPressDelay`.
* `KanbanOrderKey` fractional order keys.
