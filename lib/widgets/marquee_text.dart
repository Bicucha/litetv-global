import 'package:flutter/material.dart';

/// Single-line text that scrolls when it does not fit the given width.
/// Without animations, and when the text fits, it behaves like a regular Text
/// with an ellipsis, so nothing keeps moving.
class MarqueeText extends StatefulWidget {
  const MarqueeText(
    this.text, {
    super.key,
    this.style,
    this.animate = true,
    this.respectReduceMotion = true,
    this.gap = 48,
    this.pixelsPerSecond = 34,
  });

  final String text;
  final TextStyle? style;
  final bool animate;

  /// When true, the text is just truncated under the system reduce-motion setting.
  /// A long programme title must stay readable, so scrolling is always needed
  /// and the guide block passes false.
  final bool respectReduceMotion;
  final double gap;
  final double pixelsPerSecond;

  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  ({double width, double height}) _metrics() {
    final painter = TextPainter(
      // Text merges its style with the default style, so measure exactly
      // what will be painted.
      text: TextSpan(text: widget.text, style: DefaultTextStyle.of(context).style.merge(widget.style)),
      maxLines: 1,
      textDirection: Directionality.of(context),
      // The same text scale as at paint time: otherwise the cycle shift is
      // slightly shorter than the real width and the scroll jumps at the end.
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final size = (width: painter.width, height: painter.height);
    painter.dispose();
    return size;
  }

  Widget _text() => Text(
    widget.text,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.visible,
    style: widget.style,
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final metrics = _metrics();
        final overflow = metrics.width - constraints.maxWidth;
        final animate = widget.animate && !(widget.respectReduceMotion && MediaQuery.disableAnimationsOf(context));
        if (!animate || overflow <= 0) {
          if (_controller.isAnimating) _controller.stop();
          return Text(
            widget.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: widget.style,
          );
        }
        // Full cycle: the whole line leaves to the left and appears on the right
        // again, so the shift is the text width plus the gap, not the clipped part.
        final distance = metrics.width + widget.gap;
        final duration = Duration(milliseconds: (distance / widget.pixelsPerSecond * 1000).round());
        if (_controller.duration != duration) _controller.duration = duration;
        if (!_controller.isAnimating) _controller.repeat();
        // Positioned inside a Stack does not affect layout, and the wide line
        // is clipped by ClipRect, so the parent constraints are respected.
        return SizedBox(
          height: metrics.height,
          child: ClipRect(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) => Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned(
                    left: -_controller.value * distance,
                    top: 0,
                    child: child!,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [_text(), SizedBox(width: widget.gap), _text()],
              ),
            ),
          ),
        );
      },
    );
  }
}
