import 'package:flutter/material.dart';
import '../styles/size.dart';

/// Scales the intrinsic geometry of a single Material checkbox/radio/switch.
/// The rest of the app continues to use its real layout constraints.
/// [width] and [height] describe the control's unscaled design footprint.
class ProportionalControl extends StatelessWidget {
  const ProportionalControl({
    super.key,
    required this.child,
    this.width = 48,
    this.height = 48,
  });

  final Widget child;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    SizeConfig.bind(context);
    return SizedBox(
      width: SizeConfig.ui(width),
      height: SizeConfig.ui(height),
      child: FittedBox(
        fit: BoxFit.fill,
        child: SizedBox(width: width, height: height, child: child),
      ),
    );
  }
}
