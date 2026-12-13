import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/layout/presentation/index.dart';

class Layout extends StatefulWidget {
  final String selectedItem;
  final Widget child;

  /// False on sub-pages (e.g. a chat thread), so the left-edge swipe goes
  /// back instead of opening the drawer. The menu button still opens it.
  final bool drawerSwipeEnabled;

  const Layout({
    super.key,
    this.selectedItem = 'User',
    this.drawerSwipeEnabled = true,
    required this.child,
  });

  @override
  State<Layout> createState() => _LayoutState();
}

class _LayoutState extends State<Layout> with SingleTickerProviderStateMixin {
  late AnimationController _appBarController;
  late Animation<Offset> _appBarAnimation;
  Timer? _hideTimer;
  Orientation? _previousOrientation;
  DateTime? _currentBackPressTime;
  bool _showExitToast = false;

  @override
  void initState() {
    super.initState();
    _appBarController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _appBarAnimation = Tween<Offset>(
      begin: const Offset(0, -1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _appBarController,
      curve: Curves.easeInOut,
    ));

    _appBarController.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _startHideTimer();
    });
  }

  @override
  void dispose() {
    _appBarController.dispose();
    _hideTimer?.cancel();
    super.dispose();
  }

  void _startHideTimer() {
    if (!mounted) return;
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    if (!isLandscape) return;

    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        final currentlyLandscape =
            MediaQuery.of(context).orientation == Orientation.landscape;
        if (currentlyLandscape) {
          _appBarController.reverse();
        }
      }
    });
  }

  void _showAppBar() {
    if (!mounted) return;
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    if (!isLandscape) return;

    if (!_appBarController.isCompleted) {
      _appBarController.forward();
    }
    _startHideTimer();
  }

  @override
  Widget build(BuildContext context) {
    final currentOrientation = MediaQuery.of(context).orientation;
    final isPortrait = currentOrientation == Orientation.portrait;
    final isLandscape = !isPortrait;
    final theme = Theme.of(context);

    final selectedItem = widget.selectedItem;
    final selectedPage = widget.child;

    if (_previousOrientation != currentOrientation) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (isLandscape) {
          if (!_appBarController.isCompleted) {
            _appBarController.forward();
          }
          _startHideTimer();
        } else {
          if (!_appBarController.isCompleted) {
            _appBarController.forward();
          }
          _hideTimer?.cancel();
        }
      });
      _previousOrientation = currentOrientation;
    }

    if (isPortrait && !_appBarController.isCompleted) {
      _appBarController.forward();
      _hideTimer?.cancel();
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;

        final now = DateTime.now();
        if (_currentBackPressTime == null ||
            now.difference(_currentBackPressTime!) >
                const Duration(seconds: 2)) {
          _currentBackPressTime = now;

          setState(() => _showExitToast = true);
          return;
        }

        SystemNavigator.pop();
      },
      // SafeArea sits inside the Scaffold so its background, drawer and scrim
      // still reach the screen edge behind the home indicator.
      child: Scaffold(
        extendBodyBehindAppBar: true,
        resizeToAvoidBottomInset: false,
        appBar: isPortrait
            ? HomeNav(
                theme: theme,
                dashboardPage: true,
              )
            : null,
        // Wide chat sits on the surface; carry it into the side insets.
        backgroundColor: selectedItem == 'Chat' && isLandscape
            ? theme.colorScheme.surface
            : null,
        drawerScrimColor: Colors.black54,
        drawerEnableOpenDragGesture: widget.drawerSwipeEnabled,
        drawer: MenuDrawer(
          selectedItem: selectedItem,
        ),
        // Chat's composer and tab bar are surface-coloured, so carry that
        // colour under the home indicator. With a bottom bar set, the Scaffold
        // drops the body's bottom inset, so SafeArea adds no second gap.
        bottomNavigationBar: selectedItem == 'Chat'
            ? ColoredBox(
                color: theme.colorScheme.surface,
                child: SizedBox(height: MediaQuery.paddingOf(context).bottom),
              )
            : null,
        body: SafeArea(
          top: false,
          child: Stack(
            children: [
              NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (!isLandscape) return false;
                  if (notification is OverscrollNotification) {
                    if (notification.overscroll < -10) {
                      _showAppBar();
                    }
                  }
                  return false;
                },
                child: GestureDetector(
                  onVerticalDragUpdate: (details) {
                    if (!isLandscape) return;
                    if (details.delta.dy > 5) {
                      _showAppBar();
                    }
                  },
                  behavior: HitTestBehavior.translucent,
                  child: selectedItem == 'Kanban'
                      ? Padding(
                          padding: EdgeInsets.only(
                              top: MediaQuery.of(context).padding.top +
                                  (isPortrait ? kToolbarHeight : 10),
                              bottom: 10),
                          child: selectedPage,
                        )
                      : selectedPage,
                ),
              ),
              if (isLandscape)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SlideTransition(
                    position: _appBarAnimation,
                    child: ClipRRect(
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                        child: HomeNav(
                          theme: theme,
                          dashboardPage: true,
                        ),
                      ),
                    ),
                  ),
                ),
              const ConnectivityBanner(),
              if (_showExitToast)
                ExitToast(
                  message: 'Press back again to exit',
                  displayDuration: const Duration(seconds: 2),
                  onDismissed: () => setState(() => _showExitToast = false),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
