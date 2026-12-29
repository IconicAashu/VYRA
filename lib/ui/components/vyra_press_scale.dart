import 'package:material_ui/material_ui.dart';

/// Crisp spring press-scale feedback wrapper matching Kotlin `vyraPressScale`.
class VyraPressScale extends StatefulWidget {
  const VyraPressScale({
    super.key,
    required this.child,
    this.pressedScale = 0.96,
    this.onTap,
    this.onLongPress,
    this.enabled = true,
  });

  final Widget child;
  final double pressedScale;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool enabled;

  @override
  State<VyraPressScale> createState() => _VyraPressScaleState();
}

class _VyraPressScaleState extends State<VyraPressScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value && mounted) {
      setState(() => _pressed = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.enabled && widget.onTap != null
          ? (_) => _setPressed(true)
          : null,
      onTapUp: widget.enabled && widget.onTap != null
          ? (_) => _setPressed(false)
          : null,
      onTapCancel: () => _setPressed(false),
      onTap: widget.enabled ? widget.onTap : null,
      onLongPress: widget.enabled ? widget.onLongPress : null,
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: Duration(milliseconds: _pressed ? 90 : 180),
        curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}
