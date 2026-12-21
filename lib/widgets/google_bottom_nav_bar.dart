import 'dart:math' as math;

import 'package:bett_box/common/common.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:bett_box/models/common.dart';
import 'package:bett_box/providers/providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'wallpaper.dart';

/// How far the center start key rises above the dock's top edge. The bar
/// reserves this much extra space above itself (on top of the usual 8dp
/// gap) so the protruding key stays inside the widget's bounds: visible,
/// unclipped, and hit-testable over its full circle.
const double navBarCenterProtrusion = 14.0;

Color navBarBodyColor(ColorScheme colorScheme) {
  // FlClash-style floating dock: body sits one step deeper than the page
  // surface so the bar reads as a raised capsule over the content.
  if (colorScheme.brightness == Brightness.light) {
    return colorScheme.surfaceContainer;
  }
  return colorScheme.surfaceContainerLow;
}

double navBarSlotResistance(double slot, int count) {
  const maxOvershoot = 0.22;
  final maxIndex = math.max(0, count - 1).toDouble();
  if (slot < 0.0) {
    return -maxOvershoot * (1.0 - math.exp(slot / maxOvershoot));
  }
  if (slot > maxIndex) {
    return maxIndex +
        maxOvershoot * (1.0 - math.exp((maxIndex - slot) / maxOvershoot));
  }
  return slot;
}

class SelectionHaptic {
  int _lastTime = 0;

  void call(bool enable) {
    if (!system.isAndroid || !enable) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastTime <= 35) return;
    _lastTime = now;
    HapticFeedback.selectionClick();
  }
}

class GoogleBottomNavBar extends ConsumerStatefulWidget {
  final List<NavigationItem> navigationItems;
  final int selectedIndex;
  final ValueChanged<int> onTabChange;
  final ValueChanged<int>? onTabReselect;

  /// Optional action docked in the center slot (Zaneon start/stop key).
  /// Only used with exactly four navigation items: 首页/代理/[action]/配置/设置.
  final Widget? centerAction;

  const GoogleBottomNavBar({
    super.key,
    required this.navigationItems,
    required this.selectedIndex,
    required this.onTabChange,
    this.onTabReselect,
    this.centerAction,
  });

  @override
  ConsumerState<GoogleBottomNavBar> createState() => _GoogleBottomNavBarState();
}

class _GoogleBottomNavBarState extends ConsumerState<GoogleBottomNavBar>
    with TickerProviderStateMixin {
  late final AnimationController _posController = AnimationController.unbounded(
    vsync: this,
    value: widget.selectedIndex.toDouble(),
  );

  late final AnimationController _liftController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 140),
  );

  int? _activePointerId;
  bool _isDragging = false;
  bool _dragCancel = false;
  Offset? _downPosition;
  VelocityTracker? _velocityTracker;
  double _anchorSlot = 0.0;
  double _barWidth = 0;
  int _lastSnappedIndex = 0;
  final _haptic = SelectionHaptic();
  late final ValueNotifier<int> _highlightedIndex = ValueNotifier(
    widget.selectedIndex,
  );
  late final ValueNotifier<int?> _pressedIndex = ValueNotifier(null);
  final ValueNotifier<double> _dragOffset = ValueNotifier(0.0);

  static const double _horizontalInset = 12.0;
  static const double _centerWidth = 76.0;
  bool _centerTouch = false;

  bool get _hasCenter =>
      widget.centerAction != null && widget.navigationItems.length == 4;

  double _itemWidth(double total) =>
      _hasCenter ? (total - _centerWidth) / 4 : total / widget.navigationItems.length;

  bool _isCenterDx(double dx) {
    if (!_hasCenter || _barWidth <= 0) return false;
    final start = _itemWidth(_barWidth) * 2;
    return dx >= start && dx < start + _centerWidth;
  }

  Rect _slotTrack(Size size, double pos) {
    final iw = _itemWidth(size.width);
    double leftOf(int i) => i < 2 ? i * iw : i * iw + _centerWidth;
    final lo = pos.floor().clamp(0, 3);
    final hi = pos.ceil().clamp(0, 3);
    final frac = (pos - lo).clamp(0.0, 1.0);
    final left = leftOf(lo) + (leftOf(hi) - leftOf(lo)) * frac;
    return Rect.fromLTWH(left, 0, iw, size.height);
  }

  double? _posTarget;
  int? _jumpFromIndex;
  int? _jumpToIndex;

  void _glideTo(int index, int milliseconds) {
    _posTarget = index.toDouble();
    final fromIndex = _posController.value.round().clamp(
      0,
      widget.navigationItems.length - 1,
    );
    if ((fromIndex - index).abs() > 1 && !_isDragging) {
      _jumpFromIndex = fromIndex;
      _jumpToIndex = index;
    } else {
      _jumpFromIndex = null;
      _jumpToIndex = null;
    }
    if (milliseconds <= 0) {
      _posController.value = index.toDouble();
      _jumpFromIndex = null;
      _jumpToIndex = null;
      return;
    }
    _posController
        .animateTo(
          index.toDouble(),
          duration: Duration(milliseconds: milliseconds),
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() {
          if (mounted && _posTarget == index.toDouble()) {
            _jumpFromIndex = null;
            _jumpToIndex = null;
          }
        });
  }

  void _liftTo(double value, int milliseconds) {
    _liftController.animateTo(
      value,
      duration: Duration(milliseconds: milliseconds),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void initState() {
    super.initState();
    _lastSnappedIndex = widget.selectedIndex;
  }

  @override
  void didUpdateWidget(covariant GoogleBottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndex != oldWidget.selectedIndex &&
        _activePointerId == null) {
      _highlightedIndex.value = widget.selectedIndex;
      _lastSnappedIndex = widget.selectedIndex;
      if (!_posController.isAnimating) {
        _posController.value = widget.selectedIndex.toDouble();
      }
    }
  }

  @override
  void dispose() {
    _highlightedIndex.dispose();
    _pressedIndex.dispose();
    _dragOffset.dispose();
    _posController.dispose();
    _liftController.dispose();
    super.dispose();
  }

  double get _slotWidth {
    final count = widget.navigationItems.length;
    if (count == 0) return 0.0;
    if (_hasCenter) return math.max(0.0, _itemWidth(_barWidth));
    return math.max(0.0, _barWidth) / count;
  }

  void _commitDragOffset() {
    if (_dragOffset.value == 0.0) return;
    _posController.value = navBarSlotResistance(
      _posController.value + _dragOffset.value,
      widget.navigationItems.length,
    );
    _dragOffset.value = 0.0;
  }

  int _indexFromLocalDx(double dx) {
    final innerWidth = math.max(0.0, _barWidth);
    final count = widget.navigationItems.length;
    if (innerWidth <= 0 || count == 0) return widget.selectedIndex;
    final localDx = dx.clamp(0.0, innerWidth - 0.001);
    if (_hasCenter) {
      final iw = _itemWidth(innerWidth);
      final centerStart = iw * 2;
      if (localDx < centerStart) {
        return (localDx / iw).floor().clamp(0, 1);
      }
      if (localDx >= centerStart + _centerWidth) {
        return (2 + (localDx - centerStart - _centerWidth) / iw)
            .floor()
            .clamp(2, 3);
      }
      return widget.selectedIndex;
    }
    final slotWidth = innerWidth / count;
    return (localDx / slotWidth).floor().clamp(0, count - 1);
  }

  @override
  Widget build(BuildContext context) {
    final enableFeedback = ref.watch(
      appSettingProvider.select((state) => state.enableNavBarHapticFeedback),
    );
    final colorScheme = context.colorScheme;
    final isLight = colorScheme.brightness == Brightness.light;
    final primaryColor = colorScheme.primary;
    final onPrimaryColor = colorScheme.onPrimary;
    final onSurfaceVariantColor = colorScheme.onSurfaceVariant;

    final opacity = WallpaperBackdrop.navBarOpacityOf(context);
    final navColor = navBarBodyColor(colorScheme)
        .withValues(alpha: opacity ?? 0.96);
    final shadowStrength = isLight ? 1.0 : 3.0;

    const itemTextStyle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w500,
    );

    final count = widget.navigationItems.length;
    final localizedLabels = [
      for (final item in widget.navigationItems) item.label.localizedName,
    ];

    return SafeArea(
      top: false,
      left: false,
      right: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        // With a center key, the protrusion is reserved inside the bar's
        // own height below (the dock stays bottom-anchored in the same
        // place), so the key is neither clipped nor dead to touches on
        // its raised part.
        padding: const EdgeInsets.only(top: 8),
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) {
            if (_activePointerId != null) return;
            if (_isCenterDx(event.localPosition.dx - _horizontalInset)) {
              _centerTouch = true;
              return;
            }
            // The reserved headroom above the dock (minus the original 8dp
            // fat-finger strip) is not a tab target: only the center key
            // lives up there. Listener local dy=0 is the top of the
            // protrusion, the dock top edge is at dy=navBarCenterProtrusion,
            // so the strip is the 8dp just above the dock.
            if (_hasCenter &&
                event.localPosition.dy < navBarCenterProtrusion - 8) {
              return;
            }
            _activePointerId = event.pointer;
            _downPosition = event.localPosition;
            _velocityTracker = VelocityTracker.withKind(event.kind)
              ..addPosition(event.timeStamp, event.localPosition);
            _dragCancel = false;
            _isDragging = false;
            _dragOffset.value = 0.0;

            final touchedIndex = _indexFromLocalDx(
              event.localPosition.dx - _horizontalInset,
            );
            _anchorSlot = touchedIndex.toDouble();
            _lastSnappedIndex = touchedIndex;
            _highlightedIndex.value = touchedIndex;
            _pressedIndex.value = touchedIndex;
            if (touchedIndex != widget.selectedIndex) {
              _haptic(enableFeedback);
            }

            _posController.stop();
            _posController.value = touchedIndex.toDouble();
            _jumpFromIndex = null;
            _jumpToIndex = null;

            _liftTo(1.0, 140);
          },
          onPointerMove: (event) {
            if (_activePointerId != event.pointer || _dragCancel) return;
            final downPos = _downPosition;
            if (downPos == null) return;
            _velocityTracker?.addPosition(event.timeStamp, event.localPosition);
            final delta = event.localPosition - downPos;
            if (!_isDragging && (delta.dy < -50 || delta.dy > 80)) {
              _dragCancel = true;
              _isDragging = false;
              _velocityTracker = null;
              _pressedIndex.value = null;
              _highlightedIndex.value = widget.selectedIndex;
              _commitDragOffset();
              _glideTo(widget.selectedIndex, 180);
              _liftTo(0.0, 180);
              return;
            }

            final slotWidth = _slotWidth;
            if (!_isDragging &&
                delta.dx.abs() > 4 &&
                delta.dx.abs() >= delta.dy.abs()) {
              _isDragging = true;
              _jumpFromIndex = null;
              _jumpToIndex = null;
            }
            if (!_isDragging || slotWidth <= 0) return;

            _dragOffset.value = delta.dx / slotWidth;
            final index = (_anchorSlot + _dragOffset.value).round().clamp(
              0,
              count - 1,
            );
            _highlightedIndex.value = index;
            _pressedIndex.value = index;
            if (index != _lastSnappedIndex) {
              _lastSnappedIndex = index;
              _haptic(enableFeedback);
            }
          },
          onPointerUp: (event) {
            if (_centerTouch) {
              _centerTouch = false;
              return;
            }
            if (_activePointerId != event.pointer) return;
            _activePointerId = null;
            _pressedIndex.value = null;
            _liftTo(0.0, 180);
            if (_dragCancel) {
              _dragCancel = false;
              _isDragging = false;
              _velocityTracker = null;
              return;
            }

            final slotWidth = _slotWidth;
            final int targetIndex;
            if (_isDragging && slotWidth > 0) {
              final velocityPx =
                  _velocityTracker?.getVelocity().pixelsPerSecond.dx ?? 0.0;
              final slotVelocity = velocityPx / slotWidth;
              final currentSlot = _anchorSlot + _dragOffset.value;
              final fling = (slotVelocity * 0.16).clamp(-1.2, 1.2);
              var projected = (currentSlot + fling).round();
              if (velocityPx.abs() > 240.0) {
                final baseIndex = currentSlot.round();
                if (projected == baseIndex) {
                  projected += velocityPx.sign.toInt();
                }
              }
              targetIndex = projected.clamp(0, count - 1);

              _commitDragOffset();
              _highlightedIndex.value = targetIndex;
              final distance = (_posController.value - targetIndex.toDouble())
                  .abs();
              final snapMs = (130 + (distance * 80) - (velocityPx.abs() * 0.03))
                  .clamp(120, 220)
                  .toInt();
              _glideTo(targetIndex, snapMs);
            } else {
              targetIndex = _indexFromLocalDx(
                event.localPosition.dx - _horizontalInset,
              );
              _highlightedIndex.value = targetIndex;
              _posController.stop();
              _posController.value = targetIndex.toDouble();
            }

            _velocityTracker = null;
            final wasDragging = _isDragging;
            _isDragging = false;
            if (targetIndex != widget.selectedIndex) {
              widget.onTabChange(targetIndex);
            } else if (!wasDragging) {
              widget.onTabReselect?.call(targetIndex);
            }
          },
          onPointerCancel: (event) {
            _centerTouch = false;
            if (_activePointerId != event.pointer) return;
            _activePointerId = null;
            _isDragging = false;
            _dragCancel = false;
            _velocityTracker = null;
            _pressedIndex.value = null;
            _highlightedIndex.value = widget.selectedIndex;
            _commitDragOffset();
            _posController.stop();
            _posController.value = widget.selectedIndex.toDouble();
            _liftTo(0.0, 180);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _horizontalInset),
            child: LayoutBuilder(
              builder: (context, constraints) {
                _barWidth = constraints.maxWidth;
                const barHeight = 68.0;
                final barShape = RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(barHeight / 2),
                );

                // The outer stack is as tall as the dock plus the center
                // key's protrusion, with the dock bottom-anchored, so the
                // raised part of the key is inside every ancestor's bounds
                // and stays hit-testable (a Clip.none child overflowing a
                // 68-tall box paints but cannot be tapped above it).
                return RepaintBoundary(
                  child: SizedBox(
                    height:
                        barHeight + (_hasCenter ? navBarCenterProtrusion : 0),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: barHeight,
                          child: DecoratedBox(
                            decoration: ShapeDecoration(
                              shape: barShape,
                              shadows: [
                                BoxShadow(
                                  blurRadius: 28,
                                  offset: const Offset(0, 10),
                                  color: colorScheme.shadow.withValues(
                                    alpha: 0.12 * shadowStrength,
                                  ),
                                ),
                                BoxShadow(
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                  color: colorScheme.shadow.withValues(
                                    alpha: 0.05 * shadowStrength,
                                  ),
                                ),
                              ],
                            ),
                            child: WallpaperPatch(
                              radius: barHeight / 2,
                              child: DecoratedBox(
                                decoration: ShapeDecoration(
                                  color: navColor,
                                  shape: barShape.copyWith(
                                    side: opacity == null || opacity == 1
                                        ? const BorderSide(
                                            color: Colors.transparent,
                                          )
                                        : WallpaperScope.borderSideOf(
                                            colorScheme,
                                          ),
                                  ),
                                ),
                                // DecoratedBox (unlike Container) does not
                                // inset its child by the decoration's
                                // border width, so the stack keeps the
                                // full barHeight.
                                child: Stack(
                                  alignment: Alignment.centerLeft,
                                  clipBehavior: Clip.none,
                                  children: [
                            if (count > 0)
                              Positioned.fill(
                                child: RepaintBoundary(
                                  child: CustomPaint(
                                    painter: NavBarPillPainter(
                                      position: _posController,
                                      lift: _liftController,
                                      dragOffset: _dragOffset,
                                      count: count,
                                      slot: navBarSlotResistance,
                                      color: primaryColor,
                                      track: _hasCenter ? _slotTrack : null,
                                      // Solid filled selection block, FlClash
                                      // dock style; slight translucency only
                                      // while lifted during a drag.
                                      baseAlpha: 1.0,
                                      activeAlpha: 0.94,
                                    ),
                                  ),
                                ),
                              ),
                            RepaintBoundary(
                              child: AnimatedBuilder(
                                animation: Listenable.merge([
                                  _posController,
                                  _dragOffset,
                                  _pressedIndex,
                                  _liftController,
                                ]),
                                builder: (context, _) {
                                  final currentPos = navBarSlotResistance(
                                    _posController.value + _dragOffset.value,
                                    count,
                                  );
                                  final pressedIdx = _pressedIndex.value;
                                  final liftValue = _liftController.value;

                                  final jumpFrom = _jumpFromIndex;
                                  final jumpTo = _jumpToIndex;
                                  final isNonAdjacentJump =
                                      jumpFrom != null &&
                                      jumpTo != null &&
                                      (jumpFrom - jumpTo).abs() > 1;
                                  final minJump = isNonAdjacentJump
                                      ? math.min(jumpFrom, jumpTo)
                                      : -1;
                                  final maxJump = isNonAdjacentJump
                                      ? math.max(jumpFrom, jumpTo)
                                      : -1;

                                  final navChildren = List.generate(count, (index) {
                                      final item =
                                          widget.navigationItems[index];
                                      final isPressed = index == pressedIdx;
                                      final double itemScale;
                                      final Color itemColor;
                                      var itemSelectFactor = 0.0;
                                      if (isNonAdjacentJump &&
                                          index > minJump &&
                                          index < maxJump) {
                                        itemScale = 1.0;
                                        itemColor = onSurfaceVariantColor;
                                      } else {
                                        final double selectFactor;
                                        if (isNonAdjacentJump) {
                                          if (index == jumpFrom) {
                                            final distFromOrigin =
                                                (currentPos - jumpFrom)
                                                    .abs()
                                                    .clamp(0.0, 1.0);
                                            selectFactor =
                                                1.0 -
                                                Curves.easeOut.transform(
                                                  distFromOrigin,
                                                );
                                          } else if (index == jumpTo) {
                                            final distToTarget =
                                                (currentPos - jumpTo)
                                                    .abs()
                                                    .clamp(0.0, 1.0);
                                            selectFactor =
                                                1.0 -
                                                Curves.easeOut.transform(
                                                  distToTarget,
                                                );
                                          } else {
                                            selectFactor = 0.0;
                                          }
                                        } else {
                                          final rawDist = (currentPos - index)
                                              .abs();
                                          if (rawDist >= 1.0) {
                                            selectFactor = 0.0;
                                          } else {
                                            final dist = rawDist.clamp(
                                              0.0,
                                              1.0,
                                            );
                                            selectFactor =
                                                1.0 -
                                                Curves.easeOut.transform(dist);
                                          }
                                        }

                                        itemSelectFactor = selectFactor;
                                        if (selectFactor <= 0.0 && !isPressed) {
                                          itemScale = 1.0;
                                          itemColor = onSurfaceVariantColor;
                                        } else {
                                          itemScale = isPressed
                                              ? (1.0 - 0.05 * liftValue)
                                              : (1.0 + 0.04 * selectFactor);
                                          // Selected item sits on the solid
                                          // primary block, so it takes the
                                          // on-primary (dark on gold) color.
                                          itemColor = Color.lerp(
                                            onSurfaceVariantColor,
                                            onPrimaryColor,
                                            selectFactor,
                                          )!;
                                        }
                                      }

                                      return Expanded(
                                        child: Center(
                                          child: Transform.scale(
                                            scale: itemScale,
                                            alignment: Alignment.center,
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                IconTheme(
                                                  data: IconThemeData(
                                                    color: itemColor,
                                                    size: 24,
                                                  ),
                                                  child:
                                                      context.resolveIconWidget(
                                                        item.icon,
                                                      ) ??
                                                      item.icon,
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  localizedLabels[index],
                                                  style: itemTextStyle.copyWith(
                                                    color: itemColor,
                                                    // Discrete switch instead
                                                    // of interpolating weight,
                                                    // so the label does not
                                                    // jitter mid-slide.
                                                    fontWeight:
                                                        itemSelectFactor > 0.5
                                                            ? FontWeight.w600
                                                            : FontWeight.w500,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    });
                                  if (!_hasCenter) {
                                    return Row(children: navChildren);
                                  }
                                  return Row(
                                    children: [
                                      navChildren[0],
                                      navChildren[1],
                                      // Spacer only: the key itself is the
                                      // protruding overlay below, so the row
                                      // (and pill track) geometry is unchanged.
                                      const SizedBox(width: _centerWidth),
                                      navChildren[2],
                                      navChildren[3],
                                    ],
                                  );
                                },
                              ),
                            ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (_hasCenter)
                          Positioned(
                            left: _itemWidth(constraints.maxWidth) * 2,
                            top: 0,
                            width: _centerWidth,
                            height: barHeight + navBarCenterProtrusion,
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: widget.centerAction,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class NavBarPillPainter extends CustomPainter {
  final Animation<double> position;
  final Animation<double> lift;
  final ValueListenable<double> dragOffset;
  final int count;
  final double Function(double slot, int count) slot;
  final Color color;
  final double baseAlpha;
  final double activeAlpha;
  final Rect Function(Size size, double position)? track;

  NavBarPillPainter({
    required this.position,
    required this.lift,
    required this.dragOffset,
    required this.count,
    required this.slot,
    required this.color,
    required this.baseAlpha,
    required this.activeAlpha,
    this.track,
  }) : super(repaint: Listenable.merge([position, lift, dragOffset]));

  static const double _restingGap = 5.0;
  static const double _liftedGap = 2.0;
  static const double _restingRadius = 22.0;

  Rect pillRect(Size size) {
    // The block swells slightly while lifted, but stays inset from the bar
    // edge instead of bleeding to full height.
    final gap = _restingGap + (_liftedGap - _restingGap) * lift.value;
    final pos = slot(position.value + dragOffset.value, count);
    final slotWidth = size.width / count;
    final base =
        track?.call(size, pos) ??
        Rect.fromLTWH(pos * slotWidth, 0, slotWidth, size.height);
    final width = math.max(0.0, base.width - 2 * gap);
    return Rect.fromLTWH(
      base.center.dx - width / 2,
      gap,
      width,
      size.height - 2 * gap,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = lift.value;
    final rect = pillRect(size);
    // Rounded-rectangle block (not a full capsule); corner opens up a touch
    // while lifted, clamped so it never exceeds half the block height.
    final radius = math.min(_restingRadius + 2.0 * t, rect.height / 2);
    final alpha = baseAlpha + (activeAlpha - baseAlpha) * t;
    canvas.clipRSuperellipse(
      RSuperellipse.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(size.height / 2),
      ),
    );
    canvas.drawRSuperellipse(
      RSuperellipse.fromRectAndRadius(rect, Radius.circular(radius)),
      Paint()..color = color.withValues(alpha: alpha),
    );
  }

  @override
  bool shouldRepaint(NavBarPillPainter oldDelegate) {
    return oldDelegate.position != position ||
        oldDelegate.lift != lift ||
        oldDelegate.dragOffset != dragOffset ||
        oldDelegate.count != count ||
        oldDelegate.track != track ||
        oldDelegate.color != color ||
        oldDelegate.baseAlpha != baseAlpha ||
        oldDelegate.activeAlpha != activeAlpha;
  }
}
