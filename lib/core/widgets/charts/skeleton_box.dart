import 'package:flutter/material.dart';

/// A skeleton/placeholder widget for loading states
class SkeletonBox extends StatefulWidget {
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final EdgeInsets? margin;

  const SkeletonBox({
    Key? key,
    this.width,
    this.height = 60,
    this.borderRadius,
    this.margin,
  }) : super(key: key);

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 1500),
      vsync: this,
    )..repeat();

    _opacity = Tween<double>(begin: 0.3, end: 0.7).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Opacity(
      opacity: _opacity.value,
      child: Container(
        width: widget.width ?? double.infinity,
        height: widget.height,
        margin: widget.margin,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2A2F33) : const Color(0xFFF5F5F5),
          borderRadius: widget.borderRadius ?? BorderRadius.circular(8),
        ),
      ),
    );
  }
}
