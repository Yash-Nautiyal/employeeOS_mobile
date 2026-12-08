# scroll_edge_fade

Fades Flutter scroll views at the edges where more content is hidden, like
the iOS scroll edge effect. Content melts into whatever is behind the list
instead of being cut off by the viewport.

## Features

- **Only where it matters.** An edge fades only when more content lies
  beyond it. A list at rest at the top fades only its bottom; a list that
  fits fades nothing.
- **No painted color.** It is an alpha mask, so gradients, images and theme
  changes behind the list just show through.
- **Same on every renderer.** Uses only a gradient mask, so it looks the
  same on Skia and Impeller, iOS and Android.
- **Animated.** Each edge eases in and out as hidden content appears or
  goes, without rebuilding the list or losing its scroll position.
- **Both axes, reversed lists too.** In a chat-style `reverse: true` list
  the fade follows the screen, so the top fades when older messages hide.
- **App-wide in one line.** `ScrollEdgeFadeBehavior` fades every list and
  skips page views, wheel pickers and text fields.

## Usage

Fade every list in the app:

```dart
MaterialApp(
  scrollBehavior: const ScrollEdgeFadeBehavior(),
  home: const HomePage(),
)
```

Or fade one scroll view:

```dart
ScrollEdgeFade(
  child: ListView(children: items),
)
```

For a horizontal list, pass `axis: Axis.horizontal`.

A subtree with its own `ScrollConfiguration` replaces the app behavior. To
keep the fade there, derive from the inherited one:

```dart
ScrollConfiguration(
  behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
  child: list,
)
```

## Options

| Option | Default | What it does |
| --- | --- | --- |
| `extent` | `24` | Length of each fade in logical pixels, capped at half the viewport. |
| `strength` | `1` | How far the edge row fades. `1` is fully clear; lower values leave the viewport's clip visible as a hard line. |
| `duration` | `200 ms` | How long an edge takes to fade in or out. |
| `axis` | vertical | `ScrollEdgeFade` only: the scroll axis to fade along. The behavior picks it per list. |

`ScrollEdgeFadeState` exposes `fadeStart` and `fadeEnd`, which say which
edges are faded right now.

## How it works

The widget listens to the scroll notifications of the nearest scroll view on
its axis (nested ones are ignored) and checks whether content lies before or
after the viewport. It then masks its child with a `ShaderMask` in
`BlendMode.dstIn`: opaque in the middle, easing to clear across `extent` at
each faded edge. The ramp is a smoothstep curve built from several gradient
stops, which avoids the visible band a straight linear ramp leaves.

Every faded list draws through one extra compositing layer.

## Example

See [`example/lib/main.dart`](example/lib/main.dart).
