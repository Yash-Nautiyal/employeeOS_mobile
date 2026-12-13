import 'package:flutter/material.dart';
import 'package:responsive_popup/responsive_popup.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness b) => ThemeData(
          colorSchemeSeed: Colors.teal,
          brightness: b,
          extensions: [
            ResponsivePopupStyle(
              gradient: LinearGradient(
                begin: Alignment.bottomLeft,
                end: Alignment.topRight,
                colors: b == Brightness.dark
                    ? const [
                        Color(0xFF542F2D),
                        Color(0xFF1B1E27),
                        Color(0xFF214650)
                      ]
                    : const [
                        Color(0xFFFEEDDD),
                        Color(0xFFFBFBFB),
                        Color(0xFFE1FFFF)
                      ],
              ),
            ),
          ],
        );
    return MaterialApp(
      title: 'responsive_popup',
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      home: const PlaygroundPage(),
    );
  }
}

/// Nine anchors, at every edge, corner and the center. Settings in the
/// middle change the side, the row count (to force clamping and scrolling)
/// and the width (to go wider than the screen).
class PlaygroundPage extends StatefulWidget {
  const PlaygroundPage({super.key});

  @override
  State<PlaygroundPage> createState() => _PlaygroundPageState();
}

class _PlaygroundPageState extends State<PlaygroundPage> {
  PopupPosition _position = PopupPosition.auto;
  int _rows = 4;
  bool _wide = false;
  bool _capped = false;
  String _last = 'Tap an anchor';

  static const _anchors = [
    Alignment.topLeft,
    Alignment.topCenter,
    Alignment.topRight,
    Alignment.bottomLeft,
    Alignment.bottomCenter,
    Alignment.bottomRight,
  ];

  Widget _menu(Alignment at, {IconData icon = Icons.more_horiz}) {
    return Align(
      alignment: at,
      child: ResponsivePopupMenu(
        position: _position,
        width: _wide ? 1000 : 130,
        maxHeight: _capped ? 200 : double.infinity,
        icon: Icon(icon),
        items: [
          for (var i = 1; i <= _rows; i++)
            Padding(
              padding: const EdgeInsets.all(4),
              child: PopupItem(
                leading: const Icon(Icons.star_outline, size: 20),
                title: 'Item $i',
                onTap: () => setState(() => _last = 'Item $i at $at'),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    return Scaffold(
      appBar: AppBar(
        title: const Text('responsive_popup'),
        actions: [
          ResponsivePopupMenu(
            icon: const Icon(Icons.add),
            style: ResponsivePopupStyle(
              gradient: LinearGradient(colors: [
                theme.colorScheme.primary,
                theme.colorScheme.tertiary,
              ]),
              foregroundColor: theme.colorScheme.onPrimary,
            ),
            items: [
              for (final label in ['New chat', 'New group'])
                Padding(
                  padding: const EdgeInsets.all(4),
                  child: PopupItem(
                    title: label,
                    onTap: () => setState(() => _last = label),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            for (final at in _anchors) _menu(at),
            // Clear of the top and bottom anchor rows.
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Flex(
                direction: landscape ? Axis.horizontal : Axis.vertical,
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _menu(Alignment.center, icon: Icons.open_with),
                        Text('Opens on any side',
                            style: theme.textTheme.labelMedium),
                      ],
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 56),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_last, style: theme.textTheme.titleMedium),
                          const SizedBox(height: 12),
                          SegmentedButton<PopupPosition>(
                            showSelectedIcon: false,
                            segments: [
                              for (final p in PopupPosition.values)
                                ButtonSegment(value: p, label: Text(p.name)),
                            ],
                            selected: {_position},
                            onSelectionChanged: (s) =>
                                setState(() => _position = s.first),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('$_rows rows'),
                              Slider(
                                min: 1,
                                max: 30,
                                value: _rows.toDouble(),
                                onChanged: (v) =>
                                    setState(() => _rows = v.round()),
                              ),
                            ],
                          ),
                          SwitchListTile(
                            title: const Text('Wider than the screen'),
                            value: _wide,
                            onChanged: (v) => setState(() => _wide = v),
                          ),
                          SwitchListTile(
                            title: const Text('Cap height at 200'),
                            value: _capped,
                            onChanged: (v) => setState(() => _capped = v),
                          ),
                          const TextField(
                            decoration: InputDecoration(
                              hintText: 'Focus to open the keyboard',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
