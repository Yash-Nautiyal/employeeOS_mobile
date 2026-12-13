# responsive_popup

An anchored popup with an arrow, for Flutter. It measures itself, picks a
side that fits, and animates open and closed from its arrow.

## Features

- **Fits the space it has.** Opens on the side you ask for. No room there,
  it flips to the opposite side. No room either way, it takes the roomier
  side and its content scrolls. Wider than the screen, it is narrowed.
- **Stays on screen.** Keeps a margin (8 pt by default) from the screen
  edges, the safe area and the keyboard.
- **Keeps up.** Places itself again on rotation, when the keyboard opens or
  closes, and when its anchor moves or scrolls.
- **Arrow on target.** After clamping, the arrow still sits on the anchor's
  center line, kept off the rounded corners. It is painted with the body's
  own gradient, so it reads as one shape.
- **One motion, both ways.** Scale and fade from the arrow tip, same
  duration and curve when opening and closing. Closing is always animated:
  tap outside, item tap, back, page popped or covered, anchor scrolled
  or rotated off screen.
- **Taps outside go through.** A tap outside closes the popup and still
  reaches what is under it.
- **Themeable.** One `ThemeExtension` sets fill, gradient, text color, radius, padding,
  shadow, arrow, gaps and timing app-wide.

## Usage

A menu button:

```dart
ResponsivePopupMenu(
  icon: const Icon(Icons.more_vert),
  position: PopupPosition.left,
  items: [
    PopupItem(title: 'Rename', onTap: rename),
    PopupItem(title: 'Delete', onTap: delete),
  ],
)
```

`PopupItem` closes its popup before calling `onTap`.

Any anchor and any content:

```dart
ResponsivePopup(
  position: PopupPosition.top,
  width: 300,
  anchorBuilder: (context, popup) => GestureDetector(
    onTap: popup.toggle,
    child: const FilterChip(...),
  ),
  builder: (context) => FilterPanel(
    onApply: () => ResponsivePopup.maybeOf(context)?.hide(),
  ),
)
```

Set `maxHeight` on `ResponsivePopup` or `ResponsivePopupMenu` to cap the
popup's height, padding included; longer content scrolls. The popup still
shrinks to fit the screen.

Pass a `ResponsivePopupController` to open or close it from elsewhere.
`controller.placement` tells where it went.

## Style

Set it once in the theme. Unset fields keep their defaults.

```dart
ThemeData(
  extensions: [
    ResponsivePopupStyle(
      gradient: myGradient,
      borderRadius: 16,
      padding: EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      anchorGap: 8,
      screenMargin: 8,
    ),
  ],
)
```

Or pass `style:` to one popup.

| Field | Default |
| --- | --- |
| `color` | `colorScheme.surface` |
| `gradient` | none |
| `foregroundColor` | the theme's text and icon colors |
| `borderRadius` | 12 |
| `padding` | 12 vertical, 4 horizontal |
| `shadows` | one soft drop shadow |
| `arrowSize` | 10 (0 hides it) |
| `arrowColor` | the body's own fill |
| `anchorGap` | 8 |
| `screenMargin` | 8 |
| `duration` | 200 ms |
| `curve` | `Curves.easeOutCubic` |

## Placement rules

`computePopupPlacement` is the pure function behind it, if you want the
same rules elsewhere:

1. Try the side asked for, then the opposite side. `left` and `right` then
   try below and above.
2. `auto` takes the side with the most room that fits the whole popup.
3. Nothing fits: above or below, whichever has more room, height clamped.
4. Apply `offset`, then clamp into the usable area.
5. Arrow on the anchor's center line, at least `borderRadius + arrowSize`
   from each corner.

## Example

`example/` has anchors at the top and bottom edges and corners, plus one
in the middle that can open on any side. Controls set the side, row
count, width and a height cap, and a text field opens the keyboard.
