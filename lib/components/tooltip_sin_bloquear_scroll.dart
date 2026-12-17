import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' as rendering show MatrixUtils;

/// Muestra un aviso flotante que deja pasar los eventos a la tabla.
class TooltipSinBloquearScroll extends StatefulWidget {
  const TooltipSinBloquearScroll({
    super.key,
    required this.message,
    required this.child,
    this.constraints,
    this.waitDuration,
    this.showDuration,
  });

  final String message;
  final Widget child;
  final BoxConstraints? constraints;
  final Duration? waitDuration;
  final Duration? showDuration;

  @override
  State<TooltipSinBloquearScroll> createState() =>
      _TooltipSinBloquearScrollState();
}

class _TooltipSinBloquearScrollState extends State<TooltipSinBloquearScroll> {
  final _portal = OverlayPortalController();
  Timer? _timer;

  void _mostrar() {
    _timer?.cancel();
    _portal.show();
  }

  void _ocultarTras(Duration demora) {
    _timer?.cancel();
    if (_portal.isShowing) _timer = Timer(demora, _portal.hide);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.message.isEmpty) return widget.child;
    final tooltipTheme = TooltipTheme.of(context);
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _portal,
      overlayChildBuilder: _buildTooltip,
      child: MouseRegion(
        onEnter: (_) {
          _timer?.cancel();
          _timer = Timer(
            widget.waitDuration ?? tooltipTheme.waitDuration ?? Duration.zero,
            _mostrar,
          );
        },
        onExit: (_) => _ocultarTras(
          tooltipTheme.exitDuration ?? const Duration(milliseconds: 100),
        ),
        child: GestureDetector(
          supportedDevices: const {
            PointerDeviceKind.touch,
            PointerDeviceKind.stylus,
            PointerDeviceKind.invertedStylus,
            PointerDeviceKind.trackpad,
            PointerDeviceKind.unknown,
          },
          onLongPress: _mostrar,
          onLongPressEnd: (_) => _ocultarTras(
            widget.showDuration ??
                tooltipTheme.showDuration ??
                const Duration(milliseconds: 1500),
          ),
          child: Semantics(tooltip: widget.message, child: widget.child),
        ),
      ),
    );
  }

  Widget _buildTooltip(BuildContext context, OverlayChildLayoutInfo info) {
    if (info.childPaintTransform.determinant() == 0.0) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final tooltipTheme = TooltipTheme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final mobile = switch (theme.platform) {
      TargetPlatform.android ||
      TargetPlatform.fuchsia ||
      TargetPlatform.iOS =>
        true,
      _ => false,
    };
    final target = rendering.MatrixUtils.transformPoint(
      info.childPaintTransform,
      info.childSize.center(Offset.zero),
    );

    return Positioned.fill(
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: CustomSingleChildLayout(
            delegate: _PosicionTooltip(
              target: target,
              preferBelow: tooltipTheme.preferBelow ?? true,
              verticalOffset: tooltipTheme.verticalOffset ?? 24,
            ),
            child: Container(
              constraints: widget.constraints ??
                  tooltipTheme.constraints ??
                  BoxConstraints(minHeight: mobile ? 32 : 24),
              decoration: tooltipTheme.decoration ??
                  BoxDecoration(
                    color: (dark ? Colors.white : Colors.grey.shade700)
                        .withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(4),
                  ),
              margin: tooltipTheme.margin,
              padding: tooltipTheme.padding ??
                  EdgeInsets.symmetric(
                    horizontal: mobile ? 16 : 8,
                    vertical: 4,
                  ),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  widget.message,
                  textAlign: tooltipTheme.textAlign ?? TextAlign.start,
                  style: tooltipTheme.textStyle ??
                      theme.textTheme.bodyMedium!.copyWith(
                        color: dark ? Colors.black : Colors.white,
                        fontSize: mobile ? 14 : 12,
                      ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PosicionTooltip extends SingleChildLayoutDelegate {
  const _PosicionTooltip({
    required this.target,
    required this.preferBelow,
    required this.verticalOffset,
  });

  final Offset target;
  final bool preferBelow;
  final double verticalOffset;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) => positionDependentBox(
        size: size,
        childSize: childSize,
        target: target,
        preferBelow: preferBelow,
        verticalOffset: verticalOffset,
      );

  @override
  bool shouldRelayout(_PosicionTooltip oldDelegate) =>
      target != oldDelegate.target ||
      preferBelow != oldDelegate.preferBelow ||
      verticalOffset != oldDelegate.verticalOffset;
}
