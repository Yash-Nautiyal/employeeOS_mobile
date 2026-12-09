import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'placement.dart';
import 'popup_body.dart';
import 'popup_layout.dart';
import 'popup_style.dart';

/// Opens and closes a [ResponsivePopup] from outside it.
///
/// Inside the popup or its anchor, [ResponsivePopup.maybeOf] finds the
/// controller without passing it down.
class ResponsivePopupController {
  _ResponsivePopupState? _state;

  /// Whether the popup is open or opening. False once it starts closing.
  bool get isShowing => _state?._isOpen ?? false;

  /// Where the popup was last placed, in global coordinates.
  PopupPlacement? get placement => _state?._placement;

  /// Opens the popup. Does nothing if it is already open.
  void show() => _state?.show();

  /// Closes the popup with its close animation.
  void hide() => _state?.hide();

  /// Opens the popup if closed, else closes it.
  void toggle() => isShowing ? hide() : show();
}

/// A popup with an arrow, anchored to the widget [anchorBuilder] builds.
///
/// The popup measures itself and opens on [position] if it fits, else on
/// the opposite side; with no room either way it is clamped and its content
/// scrolls. It keeps [ResponsivePopupStyle.screenMargin] from the screen
/// edges, safe area and keyboard, and places itself again on rotation,
/// keyboard changes and when the anchor moves.
///
/// It opens and closes with the same scale and fade from its arrow tip. It
/// closes on a tap outside, on back, when the anchor's route is popped or
/// covered, when its anchor leaves the screen, and when a [PopupItem]
/// inside it is tapped. Taps outside still reach what is under them.
class ResponsivePopup extends StatefulWidget {
  const ResponsivePopup({
    super.key,
    required this.anchorBuilder,
    required this.builder,
    this.controller,
    this.position = PopupPosition.auto,
    this.offset = Offset.zero,
    this.width = 180,
    this.maxHeight = double.infinity,
    this.style,
  });

  /// Builds the anchor, usually a button that calls `controller.toggle`.
  final Widget Function(
      BuildContext context, ResponsivePopupController controller) anchorBuilder;

  /// Builds the popup's content, which sits inside a
  /// card. It is given the popup's width and at most
  /// the height that fits, so tall content should scroll.
  final WidgetBuilder builder;

  /// Optional, to open or close the popup from elsewhere.
  final ResponsivePopupController? controller;

  /// The side of the anchor to open on.
  final PopupPosition position;

  /// Nudges the popup after placing. It still stays on screen.
  final Offset offset;

  /// The popup's width, narrowed to fit the screen.
  final double width;

  /// Caps the popup's height, padding included. Content taller than this
  /// should scroll. The popup is still shortened to fit the screen.
  final double maxHeight;

  /// Overrides the theme's [ResponsivePopupStyle].
  final ResponsivePopupStyle? style;

  /// The controller of the nearest popup around [context]: the popup
  /// [context] is in, or whose anchor it is.
  static ResponsivePopupController? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_PopupScope>()?.controller;

  @override
  State<ResponsivePopup> createState() => _ResponsivePopupState();
}

class _ResponsivePopupState extends State<ResponsivePopup> {
  final _link = LayerLink();
  final _anchorKey = GlobalKey();
  final _canPop = ValueNotifier<bool>(true);
  late final _popEntry = _PopupPopEntry(_canPop, () => hide());
  ResponsivePopupController? _ownController;

  OverlayEntry? _entry;
  GlobalKey<_PopupOverlayState>? _overlayKey;
  bool _closing = false;
  PopupPlacement? _placement;
  ModalRoute<Object?>? _route;

  ResponsivePopupController get _controller =>
      widget.controller ?? (_ownController ??= ResponsivePopupController());

  bool get _isOpen => _entry != null && !_closing;

  @override
  void initState() {
    super.initState();
    _controller._state = this;
  }

  @override
  void didUpdateWidget(ResponsivePopup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      final old = oldWidget.controller ?? _ownController;
      if (old?._state == this) old!._state = null;
      _controller._state = this;
    }
    // Rebuild an open popup with the new settings. Not now: the overlay
    // sits above this widget and has already built this frame.
    if (_entry != null) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _entry?.markNeedsBuild();
      });
    }
  }

  bool _active = true;

  @override
  void activate() {
    super.activate();
    _active = true;
  }

  @override
  void deactivate() {
    _active = false;
    super.deactivate();
  }

  RenderBox? _anchorBox() => _active
      ? _anchorKey.currentContext?.findRenderObject() as RenderBox?
      : null;

  void show() {
    if (!mounted || _isOpen) return;
    if (_entry != null) {
      // Still closing: turn it around.
      _closing = false;
      _overlayKey?.currentState?.open();
      _watchRoute();
      return;
    }
    final key = _overlayKey = GlobalKey<_PopupOverlayState>();
    _entry = OverlayEntry(
      builder: (_) => _PopupOverlay(
        key: key,
        link: _link,
        anchor: _anchorBox,
        groupId: this,
        position: widget.position,
        offset: widget.offset,
        width: widget.width,
        maxHeight: widget.maxHeight,
        style: ResponsivePopupStyle.resolve(context, widget.style),
        onTapOutside: hide,
        onAnchorHidden: hide,
        onDismissed: () {
          if (_closing) _removeEntry();
        },
        onPlacement: (p) => _placement = p,
        child: _PopupScope(
          controller: _controller,
          child: Builder(builder: widget.builder),
        ),
      ),
    );
    Overlay.of(context, rootOverlay: true).insert(_entry!);
    _watchRoute();
  }

  void hide() {
    if (!_isOpen) return;
    _closing = true;
    _canPop.value = true;
    final overlay = _overlayKey?.currentState;
    if (overlay == null) {
      _removeEntry();
    } else {
      overlay.close();
    }
  }

  void _removeEntry() {
    _entry
      ?..remove()
      ..dispose();
    _entry = null;
    _overlayKey = null;
    _closing = false;
  }

  /// Back closes the popup instead of the page, and leaving the page (pop,
  /// or a page pushed over it) closes it alongside the page transition.
  ///
  /// Stays registered until dispose: unregistering from inside a pop
  /// callback would change the route's entries while it walks them.
  void _watchRoute() {
    _canPop.value = false;
    final route = ModalRoute.of(context);
    if (route == _route) return;
    _unwatchRoute();
    if (route == null) return;
    _route = route;
    route.registerPopEntry(_popEntry);
    route.animation?.addStatusListener(_onRouteStatus);
    route.secondaryAnimation?.addStatusListener(_onCoveredStatus);
  }

  void _unwatchRoute() {
    final route = _route;
    if (route == null) return;
    _route = null;
    route.unregisterPopEntry(_popEntry);
    route.animation?.removeStatusListener(_onRouteStatus);
    route.secondaryAnimation?.removeStatusListener(_onCoveredStatus);
  }

  void _onRouteStatus(AnimationStatus status) {
    if (status == AnimationStatus.reverse) hide();
  }

  void _onCoveredStatus(AnimationStatus status) {
    if (status == AnimationStatus.forward) hide();
  }

  @override
  void dispose() {
    _unwatchRoute();
    _removeEntry();
    if (_controller._state == this) _controller._state = null;
    _canPop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _PopupScope(
      controller: _controller,
      child: TapRegion(
        groupId: this,
        child: CompositedTransformTarget(
          key: _anchorKey,
          link: _link,
          child: Builder(
            builder: (context) => widget.anchorBuilder(context, _controller),
          ),
        ),
      ),
    );
  }
}

class _PopupPopEntry extends PopEntry<Object?> {
  _PopupPopEntry(this.canPopNotifier, this.onBlockedPop);

  @override
  final ValueListenable<bool> canPopNotifier;
  final VoidCallback onBlockedPop;

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {
    if (!didPop) onBlockedPop();
  }
}

class _PopupScope extends InheritedWidget {
  const _PopupScope({required this.controller, required super.child});

  final ResponsivePopupController controller;

  @override
  bool updateShouldNotify(_PopupScope oldWidget) =>
      controller != oldWidget.controller;
}

/// The overlay entry: follows the anchor, runs the animation and reports
/// taps outside.
class _PopupOverlay extends StatefulWidget {
  const _PopupOverlay({
    super.key,
    required this.link,
    required this.anchor,
    required this.groupId,
    required this.position,
    required this.offset,
    required this.width,
    required this.maxHeight,
    required this.style,
    required this.onTapOutside,
    required this.onAnchorHidden,
    required this.onDismissed,
    required this.onPlacement,
    required this.child,
  });

  final LayerLink link;
  final RenderBox? Function() anchor;
  final Object groupId;
  final PopupPosition position;
  final Offset offset;
  final double width;
  final double maxHeight;
  final ResolvedPopupStyle style;
  final VoidCallback onTapOutside;
  final VoidCallback onAnchorHidden;
  final VoidCallback onDismissed;
  final ValueChanged<PopupPlacement> onPlacement;
  final Widget child;

  @override
  State<_PopupOverlay> createState() => _PopupOverlayState();
}

class _PopupOverlayState extends State<_PopupOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.style.duration,
  )..addStatusListener((status) {
      if (status == AnimationStatus.dismissed) widget.onDismissed();
    });

  // No reverseCurve: closing retraces opening.
  late final Animation<double> _animation =
      CurvedAnimation(parent: _controller, curve: widget.style.curve);

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  void open() => _controller.forward();

  void close() {
    if (_controller.isDismissed) {
      widget.onDismissed();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // The keyboard covers the bottom safe area, so take whichever is more.
    final insets = EdgeInsets.fromLTRB(
      mq.padding.left > mq.viewInsets.left
          ? mq.padding.left
          : mq.viewInsets.left,
      mq.padding.top > mq.viewInsets.top ? mq.padding.top : mq.viewInsets.top,
      mq.padding.right > mq.viewInsets.right
          ? mq.padding.right
          : mq.viewInsets.right,
      mq.padding.bottom > mq.viewInsets.bottom
          ? mq.padding.bottom
          : mq.viewInsets.bottom,
    );
    return TapRegion(
      groupId: widget.groupId,
      onTapOutside: (_) => widget.onTapOutside(),
      child: CompositedTransformFollower(
        link: widget.link,
        showWhenUnlinked: false,
        child: PopupLayout(
          anchor: widget.anchor,
          screenSize: mq.size,
          insets: insets,
          position: widget.position,
          offset: widget.offset,
          width: widget.width,
          style: widget.style,
          animation: _animation,
          onPlacement: widget.onPlacement,
          onAnchorHidden: widget.onAnchorHidden,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: widget.maxHeight),
            child: PopupBody(style: widget.style, child: widget.child),
          ),
        ),
      ),
    );
  }
}
