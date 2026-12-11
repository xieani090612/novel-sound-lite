// 精简版（lite 分支）的裁剪开关。
//
// 这个文件是 lite 分支与上游之间的唯一「裁剪入口」：所有功能删减都从这里
// 取值，不要在业务文件里写死 false，否则合并上游时冲突会被掩盖、也看不出
// 哪一块被裁掉了。
//
// 切回完整功能（不用切分支）：
//   flutter build apk --dart-define=LITE=false
//
// 约定：开关只控制「入口与默认值」，不删除数据层。删掉数据层会让上游合并
// 变成大范围冲突，精简版的目标是「界面与包体变轻」，不是「源码变少」。

/// 是否构建精简版。默认 true：在 lite 分支上直接 `flutter run` 就是精简形态。
const bool kLiteBuild = bool.fromEnvironment('LITE', defaultValue: true);

/// 精简版逐个功能的开关。
///
/// 这里用「可变的类 + getter」而不是 const 常量，是因为上游的 500 多个测试是
/// 按完整功能写的（设置页必须出现「短剧设置」、底部必须有四个入口……）。
/// 测试入口 `test/flutter_test_config.dart` 统一调用 [debugForceFullFeatures]，
/// 上游测试因此一行都不用改；精简版自己的测试再单独关掉它。
class Lite {
  Lite._();

  static bool _forceFull = false;

  /// 测试 / 本地调试用：本次运行按完整功能走，不改变 [kLiteBuild]。
  static void debugForceFullFeatures() => _forceFull = true;

  /// 当前是否真的按精简版运行。
  static bool get isLite => kLiteBuild && !_forceFull;

  /// 短剧 / 漫剧 / 视频流。关闭后沿用 `DramaFeaturePreferences` 自己的
  /// 关闭路径：首页分类与卡片被过滤、底部 tab 消失、详情页入口隐藏。
  static bool get dramaEnabled => !isLite;

  /// 漫画阅读。
  static bool get comicEnabled => !isLite;

  /// AI 阅读优化（校对 / 反馈 / 预校对 / 预算）。
  ///
  /// 上游默认值本来就是「关闭」，要用户自己配 provider 才会出现；精简版进一步
  /// 隐藏设置入口，避免用户面对一个配不上的功能。
  static bool get aiEnabled => !isLite;

  /// 书源插件（导入 / 启用 / 卸载本地 ZIP 书源）。
  static bool get pluginsEnabled => !isLite;

  /// 自定义主题包与主题库。
  static bool get themePackagesEnabled => !isLite;

  /// 多端同步（WebDAV）与旧 WebDAV 迁移。本地备份 / 恢复不受影响。
  static bool get syncEnabled => !isLite;

  /// 桌面端外壳（Windows / Linux / macOS 的窗口、快捷键、SMTC 等）。
  static bool get desktopEnabled => !isLite;

  static const Set<String> _noKinds = <String>{};
  static const Set<String> _comicKinds = <String>{'manga'};

  /// 精简版不展示的媒体类型。
  ///
  /// 列表 / 搜索 / 详情的过滤本来就在用 `DramaFeaturePreferences.allowsKind`，
  /// 这里只补它没覆盖的漫画类型，和它串联使用。
  static Set<String> get hiddenKinds => comicEnabled ? _noKinds : _comicKinds;

  /// 精简版是否允许这条媒体类型进入列表 / 详情。
  static bool allowsKind(String? kind) => !hiddenKinds.contains(kind);
}
