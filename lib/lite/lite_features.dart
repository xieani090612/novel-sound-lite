/// 精简版功能开关。
///
/// 这是「什锦铺 Lite」唯一决定界面与数据分支的入口。编译期用
/// `--dart-define=LITE=false` 可切回完整功能；默认（不定义或 =true）为精简版。
///
/// 精简版定位：只保留 首页 / 搜索 / 书架 / 阅读 / 听书。短剧（含漫剧、
/// 视频）已从代码中整体删除，不存在任何开启路径，[dramaEnabled] 恒为
/// false；漫画、AI 阅读、书源插件、多端同步、主题包、桌面端按开关隐藏。
library;

const bool kLiteBuild = bool.fromEnvironment('LITE', defaultValue: true);

class Lite {
  Lite._();

  /// 测试入口：[test/flutter_test_config.dart] 统一调用，让上游测试跑完整
  /// 功能（漫画 / AI / 同步等），只有短剧因为代码已删除而无法恢复。
  static bool _forceFull = false;

  static void debugForceFullFeatures() => _forceFull = true;

  static bool get isLite => kLiteBuild && !_forceFull;

  /// 短剧已整体删除，恒为关闭。
  static bool get dramaEnabled => false;

  static bool get comicEnabled => !isLite;
  static bool get aiEnabled => !isLite;
  static bool get pluginsEnabled => !isLite;
  static bool get themePackagesEnabled => !isLite;
  static bool get syncEnabled => !isLite;
  static bool get desktopEnabled => !isLite;

  /// 精简版去掉所有模糊效果：玻璃折射、滚动边缘模糊、封面背景模糊。
  static bool get blurEnabled => !isLite;

  /// 精简版默认减弱动效：切页、菜单伸展、内容切入全部直接落位。
  static bool get reduceMotion => isLite;

  /// 精简版不使用立体书架（它是动效最重的一块），只保留列表 / 宫格。
  static bool get shelf3dEnabled => false;

  /// 精简版不展示的内容类型：漫画、短剧、漫剧、视频。
  static const Set<String> _hiddenKinds =
      <String>{'manga', 'video', 'manju'};

  static Set<String> get hiddenKinds => _hiddenKinds;

  static bool allowsKind(String? kind) => !_hiddenKinds.contains(kind);

  /// 精简版不展示的文案入口（顶栏分类 / 榜单 / 频道名）。
  static const Set<String> _hiddenLabels = <String>{
    '漫画',
    '短剧',
    '漫剧',
    '视频',
    '看剧',
    '有声漫画',
  };

  static bool allowsLabel(String label) => !_hiddenLabels.contains(label.trim());
}
