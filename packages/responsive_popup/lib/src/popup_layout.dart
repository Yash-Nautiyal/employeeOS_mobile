import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'placement.dart';
import 'popup_style.dart';

/// Places its child next to [anchor] and paints the arrow and the
/// open/close animation.
///
/// Sits inside a [CompositedTransformFollower] whose leader is [anchor], so
/// its origin is the anchor's top left. Each layout measures the child,
/// works out a [PopupPlacement] in global coordinates against the screen,
/// and shifts the child there. It lays out again when the screen, insets
/// or the anchor's rect change (rotation, keyboard, scrolling).
class PopupLayout extends SingleChildRenderObjectWidget {
  const PopupLayout({
    super.key,
    required this.anchor,
    required this.screenSize,
    required this.insets,
    required this.position,
    required this.offset,
    required this.width,
    required this.style,
    required this.animation,
    this.onPlacement,
    this.onAnchorHidden,
    super.child,
  });

  final RenderBox? Function() anchor;
  final Size screenSize;
  final EdgeInsets insets;
  final PopupPosition position;
  final Offset offset;
  final double width;
  final ResolvedPopupStyle style;
  final Animation<double> animation;
  final ValueChanged<PopupPlacement>? onPlacement;

  /// Called once when the anchor leaves the visible screen, e.g. it
  /// scrolled away or a rotation moved it off screen.
  final VoidCallback? onAnchorHidden;

  @override
  RenderPopupLayout createRenderObject(BuildContext context) =>
      RenderPopupLayout(
        anchor: anchor,
        screenSize: screenSize,
        insets: insets,
        position: position,
        offset: offset,
        width: width,
        style: style,
        animation: animation,
        onPlacement: onPlacement,
        onAnchorHidden: onAnchorHidden,
      );

  @override
  void updateRenderObject(
      BuildContext context, RenderPopupLayout renderObject) {
    renderObject
      ..anchor = anchor
      ..screenSize = screenSize
      ..insets = insets
      ..position = position
      ..offset = offset
      ..width = width
      ..style = style
      ..animation = animation
      ..onPlacement = onPlacement
      ..onAnchorHidden = onAnchorHidden;
  }
}

class RenderPopupLayout extends RenderShiftedBox {
  RenderPopupLayout({
    required RenderBox? Function() anchor,
    required Size screenSize,
    required EdgeInsets insets,
    required PopupPosition position,
    required Offset offset,
    required double width,
    required ResolvedPopupStyle style,
    required Animation<double> animation,
    this.onPlacement,
    this.onAnchorHidden,
  })  : _anchor = anchor,
        _screenSize = screenSize,
        _insets = insets,
        _position = position,
        _offset = offset,
        _width = width,
        _style = style,
        _animation = animation,
        super(null);

  /// How much smaller the popup starts, as a fraction of full size.
  static const double startScale = 0.9;

  RenderBox? Function() _anchor;
  set anchor(RenderBox? Function() v) {
    _anchor = v;
    markNeedsLayout();
  }

  Size _screenSize;
  set screenSize(Size v) {
    if (v == _screenSize) return;
    _screenSize = v;
    markNeedsLayout();
  }

  EdgeInsets _insets;
  set insets(EdgeInsets v) {
    if (v == _insets) return;
    _insets = v;
    markNeedsLayout();
  }

  PopupPosition _position;
  set position(PopupPosition v) {
    if (v == _position) return;
    _position = v;
    markNeedsLayout();
  }

  Offset _offset;
  set offset(Offset v) {
    if (v == _offset) return;
    _offset = v;
    markNeedsLayout();
  }

  double _width;
  set width(double v) {
    if (v == _width) return;
    _width = v;
    markNeedsLayout();
  }

  ResolvedPopupStyle _style;
  set style(ResolvedPopupStyle v) {
    _style = v;
    markNeedsLayout();
  }

  Animation<double> _animation;
  set animation(Animation<double> v) {
    if (v == _animation) return;
    if (attached) _animation.removeListener(markNeedsPaint);
    _animation = v;
    if (attached) _animation.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  ValueChanged<PopupPlacement>? onPlacement;
  VoidCallback? onAnchorHidden;
  bool _hiddenReported = false;

  PopupPlacement? _placement;
  Rect? _anchorRect;
  bool _relayoutScheduled = false;

  /// The anchor's rect in global coordinates, or null when it is gone.
  Rect? _readAnchor() {
    final box = _anchor();
    if (box == null || !box.attached || !box.hasSize) return null;
    return MatrixUtils.transformRect(
        box.getTransformTo(null), Offset.zero & box.size);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _animation.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _animation.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  void performLayout() {
    size = constraints.biggest;
    final child = this.child;
    if (child == null) return;
    // Reading another subtree's transform is only allowed in a callback.
    Rect? read;
    invokeLayoutCallback<BoxConstraints>((_) => read = _readAnchor());
    final anchor = _anchorRect = read;
    if (anchor == null) {
      _placement = null;
      child.layout(constraints.loosen());
      return;
    }

    var bounds = _insets.deflateRect(Offset.zero & _screenSize);
    _reportIfHidden(anchor, bounds);
    final m = _style.screenMargin;
    bounds = Rect.fromLTRB(
      bounds.left + m,
      bounds.top + m,
      // Keep the rect valid on screens smaller than the margins.
      (bounds.right - m).clamp(bounds.left + m, double.infinity),
      (bounds.bottom - m).clamp(bounds.top + m, double.infinity),
    );

    final w = _width.clamp(0.0, bounds.width);
    child.layout(
      BoxConstraints(minWidth: w, maxWidth: w, maxHeight: bounds.height),
      parentUsesSize: true,
    );
    final placement = computePopupPlacement(
      anchor: anchor,
      bounds: bounds,
      size: child.size,
      position: _position,
      offset: _offset,
      anchorGap: _style.anchorGap,
      arrowInset: _style.arrowInset,
    );
    if (placement.rect.height < child.size.height) {
      // Not enough room: pin the height so the content scrolls.
      child.layout(BoxConstraints.tight(placement.rect.size),
          parentUsesSize: true);
    }
    (child.parentData! as BoxParentData).offset =
        placement.rect.topLeft - anchor.topLeft;
    if (placement != _placement) {
      _placement = placement;
      onPlacement?.call(placement);
    }
  }

  void _reportIfHidden(Rect anchor, Rect visible) {
    final hidden = !visible.overlaps(anchor);
    if (hidden && !_hiddenReported) {
      // Not during layout: the owner may rebuild in response.
      SchedulerBinding.instance
          .addPostFrameCallback((_) => onAnchorHidden?.call());
    }
    _hiddenReported = hidden;
  }

  /// Lays out again next frame if the anchor moved or resized since the
  /// last layout, e.g. it scrolled or the keyboard pushed it up.
  void _checkAnchor() {
    if (_relayoutScheduled) return;
    final now = _readAnchor();
    final then = _anchorRect;
    if (now == then) return;
    if (now != null &&
        then != null &&
        (now.left - then.left).abs() < 0.5 &&
        (now.top - then.top).abs() < 0.5 &&
        (now.width - then.width).abs() < 0.5 &&
        (now.height - then.height).abs() < 0.5) {
      return;
    }
    _relayoutScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _relayoutScheduled = false;
      if (attached) markNeedsLayout();
    });
  }

  /// The arrow tip in this box's coordinates.
  Offset? get _localTip {
    final p = _placement, a = _anchorRect;
    if (p == null || a == null) return null;
    return p.arrowTip(_style.arrowSize) - a.topLeft;
  }

  final _opacityHandle = LayerHandle<OpacityLayer>();
  final _transformHandle = LayerHandle<TransformLayer>();

  @override
  void paint(PaintingContext context, Offset offset) {
    _checkAnchor();
    final child = this.child;
    final tip = _localTip;
    final t = _animation.value;
    if (child == null || tip == null || t <= 0) {
      _opacityHandle.layer = null;
      _transformHandle.layer = null;
      return;
    }
    final scale = lerpDouble(startScale, 1, t)!;
    // Scale about the arrow tip: p' = scale * p + (1 - scale) * tip.
    final transform = Matrix4.diagonal3Values(scale, scale, 1)
      ..setTranslationRaw(tip.dx * (1 - scale), tip.dy * (1 - scale), 0);

    void paintBody(PaintingContext context, Offset offset) {
      _transformHandle.layer = context.pushTransform(
        needsCompositing,
        offset,
        transform,
        (context, offset) {
          final bodyOffset = (child.parentData! as BoxParentData).offset;
          context.paintChild(child, offset + bodyOffset);
          _paintArrow(context.canvas, (offset + bodyOffset) & child.size);
        },
        oldLayer: _transformHandle.layer,
      );
    }

    _opacityHandle.layer = context.pushOpacity(
      offset,
      (t.clamp(0.0, 1.0) * 255).round(),
      paintBody,
      oldLayer: _opacityHandle.layer,
    );
  }

  void _paintArrow(Canvas canvas, Rect body) {
    final p = _placement!;
    final s = _style.arrowSize;
    if (s <= 0) return;
    final a = p.arrowPosition;
    final List<Offset> points = switch (p.arrowSide) {
      PopupArrowSide.top => [
          Offset(body.left + a - s, body.top),
          Offset(body.left + a, body.top - s),
          Offset(body.left + a + s, body.top),
        ],
      PopupArrowSide.bottom => [
          Offset(body.left + a - s, body.bottom),
          Offset(body.left + a, body.bottom + s),
          Offset(body.left + a + s, body.bottom),
        ],
      PopupArrowSide.left => [
          Offset(body.left, body.top + a - s),
          Offset(body.left - s, body.top + a),
          Offset(body.left, body.top + a + s),
        ],
      PopupArrowSide.right => [
          Offset(body.right, body.top + a - s),
          Offset(body.right + s, body.top + a),
          Offset(body.right, body.top + a + s),
        ],
    };
    final path = Path()..addPolygon(points, true);
    final gradient = _style.gradient;
    final paint = Paint();
    if (_style.arrowColor != null) {
      paint.color = _style.arrowColor!;
    } else if (gradient != null) {
      // Same shader rect as the body, so the arrow carries its gradient on.
      paint.shader = gradient.createShader(body);
    } else {
      paint.color = _style.color;
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // The popup sits outside this box's bounds, so skip the size check.
    // Nothing is hit while closing, so a closing popup never eats a tap.
    final status = _animation.status;
    if (_placement == null ||
        status == AnimationStatus.reverse ||
        status == AnimationStatus.dismissed) {
      return false;
    }
    if (hitTestChildren(result, position: position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }

  @override
  void dispose() {
    _opacityHandle.layer = null;
    _transformHandle.layer = null;
    super.dispose();
  }
}
