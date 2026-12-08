import 'package:flutter/material.dart';
import 'package:scroll_edge_fade/scroll_edge_fade.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'scroll_edge_fade',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      // Every list in the app fades where more content is hidden.
      scrollBehavior: const ScrollEdgeFadeBehavior(),
      home: const ExamplePage(),
    );
  }
}

class ExamplePage extends StatelessWidget {
  const ExamplePage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('scroll_edge_fade')),
      body: DecoratedBox(
        // The fade paints no color, so this gradient shows through it.
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [scheme.primaryContainer, scheme.tertiaryContainer],
          ),
        ),
        child: Column(
          children: [
            SizedBox(
              height: 96,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(16),
                itemCount: 20,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => CircleAvatar(child: Text('${i + 1}')),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: 40,
                      itemBuilder: (_, i) => Card(
                        child: ListTile(title: Text('Item ${i + 1}')),
                      ),
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    // Chat-style: newest at the bottom, so at rest only the
                    // top edge has hidden content.
                    child: ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(16),
                      itemCount: 40,
                      itemBuilder: (_, i) => Align(
                        alignment: i.isEven
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Card(
                          color: i.isEven ? scheme.primary : scheme.surface,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              'Message ${40 - i}',
                              style: TextStyle(
                                color: i.isEven
                                    ? scheme.onPrimary
                                    : scheme.onSurface,
                              ),
                            ),
                          ),
                        ),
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
