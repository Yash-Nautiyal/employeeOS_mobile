import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:kanban_flow/kanban_flow.dart';

import 'theme/app_pallete.dart';
import 'theme/app_theme.dart';

void main() => runApp(const ExampleApp());

// Visual constants copied from employeeOS KanbanDimensions.
const double _kItemRadius = 12;
const double _kColumnWidth = 300;
const double _kColumnRadius = 16;
const EdgeInsets _kColumnPadding = EdgeInsets.all(16);
const EdgeInsets _kSectionHeaderPadding =
    EdgeInsets.symmetric(horizontal: 16, vertical: 12);

class Assignee {
  const Assignee(this.name);
  final String name;
  String get initials {
    final parts = name.trim().split(' ');
    final first = parts.first.isNotEmpty ? parts.first[0] : '';
    final last = parts.length > 1 && parts.last.isNotEmpty ? parts.last[0] : '';
    return (first + last).toUpperCase();
  }
}

class Task {
  const Task(this.id, this.title, this.priority, this.date,
      [this.assignees = const [], this.openSubtasks = 0]);
  final String id;
  final String title;
  final String priority;
  final String date;
  final List<Assignee> assignees;

  /// Unfinished subtasks; the server refuses Archive while any remain.
  final int openSubtasks;
}

class Lane {
  Lane(this.id, this.title, this.createdByMe, this.assignedToMe);
  final String id;
  final String title;
  final List<Task> createdByMe;
  final List<Task> assignedToMe;
  int get total => createdByMe.length + assignedToMe.length;
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      home: const BoardPage(),
    );
  }
}

class BoardPage extends StatefulWidget {
  const BoardPage({super.key});

  @override
  State<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends State<BoardPage> {
  final _boardScroll = ScrollController();

  @override
  void dispose() {
    _boardScroll.dispose();
    super.dispose();
  }

  // Same board as the employeeOS demo account.
  static const _five = [
    Assignee('Ava Stone'),
    Assignee('Ben Ortiz'),
    Assignee('Cara Lee'),
    Assignee('Dan Wu'),
    Assignee('Eli Park'),
  ];

  late final List<Lane> lanes = [
    Lane('pending', 'Pending', [
      const Task('p1', 'Design onboarding flow', 'High', '2-6 Dec', _five, 2),
      const Task('p2', 'Write API docs', 'Medium', '4 Dec'),
      const Task('p3', 'Payroll export', 'Low', ''),
      const Task('p4', 'Review hiring pipeline', 'Medium', '8 Dec'),
      const Task('p5', 'Quarterly OKRs', 'High', '10 Dec'),
      const Task('p6', 'Fix login bug', 'High', ''),
      const Task('p7', 'Update leave policy', 'Low', '12 Dec'),
      const Task('p8', 'Plan team offsite', 'Medium', '15-18 Dec'),
    ], [
      const Task('a1', 'Assigned: client demo prep', 'High', '5 Dec'),
    ]),
    Lane('inprogress', 'InProgress', [
      const Task('t1', 'test 2', 'Medium', ''),
    ], []),
    Lane('review', 'Review', [
      const Task('t2', 'New Feature Task', 'Medium', ''),
      const Task('t3', 'test', 'High', '14-27 Jun', _five, 1),
    ], [
      const Task('a2', 'Assigned: security review', 'Medium', ''),
    ]),
    Lane('archived', 'Archived', [], []),
  ];

  List<Task> _list(Lane lane, Object group) =>
      group == 'Created by me' ? lane.createdByMe : lane.assignedToMe;

  /// Optimistic move, then a fake server call. Like employeeOS, the server
  /// refuses Archive while subtasks are open, and the board rolls back.
  /// When on, every list stays sorted by priority: a dropped card shows its
  /// ghost where the finger is, lands there, then glides to its sorted slot.
  bool _sortByPriority = false;

  static const _rank = {'High': 0, 'Medium': 1, 'Low': 2};

  /// Stable priority sort (List.sort is not stable).
  void _sort(List<Task> list) {
    final order = {for (var i = 0; i < list.length; i++) list[i]: i};
    list.sort((a, b) {
      final r = (_rank[a.priority] ?? 3).compareTo(_rank[b.priority] ?? 3);
      return r != 0 ? r : order[a]!.compareTo(order[b]!);
    });
  }

  void _sortAll() {
    for (final l in lanes) {
      _sort(l.createdByMe);
      _sort(l.assignedToMe);
    }
  }

  void _onMove(KanbanMove<Lane, Task> m) {
    setState(() {
      _list(m.fromColumn, m.fromGroup).removeAt(m.fromIndex);
      final to = _list(m.toColumn, m.toGroup)..insert(m.toIndex, m.item);
      if (_sortByPriority) _sort(to);
    });
    if (m.toColumn.id != 'archived' || m.item.openSubtasks == 0) return;
    Future.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      final to = _list(m.toColumn, m.toGroup);
      final i = to.indexOf(m.item);
      if (i < 0) return; // moved again meanwhile
      setState(() {
        to.removeAt(i);
        final from = _list(m.fromColumn, m.fromGroup);
        from.insert(m.fromIndex.clamp(0, from.length), m.item);
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content:
              Text('Please complete all subtasks before moving to Archive')));
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Mirrors the employeeOS shell: SafeArea(top: false) > Scaffold with a
    // 70px blurred AppBar, body padded by status bar + kToolbarHeight.
    final topInset = MediaQuery.of(context).padding.top;
    return SafeArea(
      top: false,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        // employeeOS HomeNav: 70px toolbar inside a kToolbarHeight slot.
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(kToolbarHeight),
          child: AppBar(
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            toolbarHeight: 70,
            titleSpacing: 0,
            leading: IconButton(
              onPressed: () {},
              icon:
                  SvgPicture.asset('assets/icons/ic-menu-item.svg', width: 24),
            ),
          ),
        ),
        body: Padding(
          padding: EdgeInsets.only(top: topInset + kToolbarHeight, bottom: 10),
          child: Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Text('Kanban', style: theme.textTheme.displaySmall),
                  const Spacer(),
                  Text('Sort by priority', style: theme.textTheme.bodySmall),
                  Switch(
                    value: _sortByPriority,
                    onChanged: (v) => setState(() {
                      _sortByPriority = v;
                      if (v) _sortAll();
                    }),
                  ),
                ]),
                Expanded(
                  child: Scrollbar(
                    controller: _boardScroll,
                    thumbVisibility: false,
                    child: ScrollConfiguration(
                      behavior:
                          const ScrollBehavior().copyWith(scrollbars: false),
                      child: KanbanBoard<Lane, Task>(
                        controller: _boardScroll,
                        lockGroups: true,
                        columns: lanes,
                        columnKey: (l) => l.id,
                        itemKey: (t) => t.id,
                        groupsOf: (l) => [
                          KanbanGroup(
                              id: 'Created by me', items: l.createdByMe),
                          KanbanGroup(
                              id: 'Assigned to me', items: l.assignedToMe),
                        ],
                        columnDecoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(_kColumnRadius),
                        ),
                        columnHeaderBuilder: (context, lane) =>
                            _ColumnHeader(title: lane.title, count: lane.total),
                        groupHeaderBuilder: (context, lane, group) => Container(
                          padding: _kSectionHeaderPadding,
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                  color: theme.dividerColor.withAlpha(100)),
                            ),
                          ),
                          child: Row(children: [
                            Text(
                              '${group.id} (${group.items.length})',
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: theme.disabledColor),
                            ),
                          ]),
                        ),
                        itemBuilder: (context, task) => _TaskCard(task: task),
                        onMove: _onMove,
                        trailing: const _AddColumnCard(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Port of employeeOS KanbanHeader (menu actions are inert here).
class _ColumnHeader extends StatelessWidget {
  const _ColumnHeader({required this.title, required this.count});
  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4, left: 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceDim,
              shape: BoxShape.circle,
            ),
            child: Text('$count',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
          ),
          IconButton(
            onPressed: () {},
            icon: SvgPicture.asset(
              'assets/icons/ic-solar_add-circle-bold.svg',
              colorFilter:
                  ColorFilter.mode(theme.disabledColor, BlendMode.srcIn),
            ),
          ),
          IconButton(
              onPressed: () {}, icon: const Icon(Icons.more_vert_rounded)),
        ],
      ),
    );
  }
}

/// Port of employeeOS KanbanTaskCard.
class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.task});
  final Task task;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = task.priority.toLowerCase();
    final dir = p == 'low' ? 'down' : (p == 'medium' ? 'right' : 'up');
    final iconColor = p == 'low'
        ? AppPallete.infoMain
        : (p == 'medium' ? AppPallete.warningMain : AppPallete.errorMain);

    return Container(
      constraints: const BoxConstraints(maxHeight: 300),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(_kItemRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: IntrinsicHeight(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700)),
                SvgPicture.asset(
                  'assets/icons/ic-solar_double-alt-arrow-$dir-bold-duotone.svg',
                  width: 20,
                  height: 20,
                  colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                SvgPicture.asset(
                  'assets/icons/ic-calender.svg',
                  colorFilter:
                      ColorFilter.mode(theme.dividerColor, BlendMode.srcIn),
                ),
                const SizedBox(width: 5),
                Text(task.date,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const Spacer(),
                if (task.assignees.isNotEmpty)
                  SizedBox(
                    width: 100,
                    height: 32,
                    child: Stack(
                      children: [
                        for (final (i, a) in task.assignees.take(3).indexed)
                          Positioned(
                            right: i * 20.0,
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: theme.scaffoldBackgroundColor,
                                    width: 2),
                              ),
                              child: CircleAvatar(
                                radius: 14,
                                child: Text(a.initials,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: AppPallete.black)),
                              ),
                            ),
                          ),
                        if (task.assignees.length > 3)
                          Positioned(
                            right: 3 * 20.0,
                            child: Container(
                              width: 32,
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color:
                                    theme.primaryColor.withValues(alpha: 0.6),
                                border: Border.all(
                                    color: theme.scaffoldBackgroundColor,
                                    width: 2),
                              ),
                              child: Text(
                                '+${task.assignees.length - 3}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: theme.primaryColorLight,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Port of employeeOS _AddColumnCard.
class _AddColumnCard extends StatelessWidget {
  const _AddColumnCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () {},
      borderRadius: BorderRadius.circular(_kColumnRadius),
      child: Container(
        width: _kColumnWidth,
        padding: _kColumnPadding,
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(_kColumnRadius),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text('Add column', style: theme.textTheme.titleMedium),
            ],
          ),
        ),
      ),
    );
  }
}
