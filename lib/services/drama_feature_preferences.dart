import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../lite/lite_features.dart';

class DramaFeaturePreferences {
  DramaFeaturePreferences._();

  static final instance = DramaFeaturePreferences._();
  static const _key = 'drama_feature_enabled';

  static bool get visible => instance.enabled.value;

  static bool allowsKind(String? kind) =>
      visible || (kind != 'video' && kind != 'manju');

  static bool allowsLabel(String label) =>
      visible || !const {'短剧', '漫剧', '视频', '有声漫画'}.contains(label.trim());

  final ValueNotifier<bool> enabled = ValueNotifier(true);

  void load(SharedPreferences preferences) {
    // 精简版不含短剧：始终按「关闭」处理，忽略历史保存值，也不再写回。
    if (!Lite.dramaEnabled) {
      enabled.value = false;
      return;
    }
    enabled.value = preferences.get(_key) != false;
  }

  Future<void> setEnabled(bool value) async {
    if (!Lite.dramaEnabled) return;
    final preferences = await SharedPreferences.getInstance();
    if (!await preferences.setBool(_key, value)) {
      throw StateError('Could not save short drama preference');
    }
    enabled.value = value;
  }
}
