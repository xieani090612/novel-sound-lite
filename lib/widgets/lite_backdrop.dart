import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../lite/lite_features.dart';

/// 可控的背景模糊层。
///
/// 精简版（[Lite.blurEnabled] 为 false）直接返回 [child]，连
/// `BackdropFilter` 的 saveLayer 都不创建——模糊是低端机上最贵的一层合成，
/// 去掉它比把 sigma 设成 0 更彻底。
class LiteBackdrop extends StatelessWidget {
  const LiteBackdrop({
    super.key,
    required this.blur,
    required this.child,
  });

  /// 模糊半径（sigma）。≤ 0 时等同于不模糊。
  final double blur;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!Lite.blurEnabled || blur <= 0) return child;
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
      child: child,
    );
  }
}
