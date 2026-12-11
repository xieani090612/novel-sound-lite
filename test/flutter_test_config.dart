import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:fqapp/lite/lite_features.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // A passing interaction test must actually hit its intended widget. Tests
  // that intentionally tap disabled controls document their local exception.
  WidgetController.hitTestWarningShouldBeFatal = true;
  // 上游测试（设置页分类、底部四个入口等）按完整功能编写；精简版只在正式
  // 构建里生效，测试默认仍跑完整功能。精简版专用测试自行关掉这个开关。
  Lite.debugForceFullFeatures();
  await testMain();
}
