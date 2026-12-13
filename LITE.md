# 什锦铺 Lite

精简版分支。与上游 `ch6vip/novel-sound` 保持可合并，裁剪通过开关 + 删除短剧代码两层完成。

## 定位

只保留 **首页 / 搜索 / 书架 / 阅读 / 听书**。短剧（含漫剧、视频）已从代码中整体删除，不存在任何开启路径。

## 构建

```bash
# 精简版（默认）
flutter build apk --release --target-platform android-arm,android-arm64

# 切回完整功能（除短剧外全部恢复）
flutter build apk --release --dart-define=LITE=false
```

`--dart-define=LITE=false` 只影响 `Lite.*` 开关；短剧代码已删除，无法通过它恢复。

v7a（armeabi-v7a）与 arm64-v8a 的预编译核心都在 `prebuilt/core/`，`android/app/build.gradle.kts` 已按 ABI 拷贝，直接用上面的 `--target-platform` 即可。

## 开关

唯一入口：`lib/lite/lite_features.dart`。

| 开关 | 精简版 | 说明 |
| --- | --- | --- |
| `Lite.dramaEnabled` | 恒 false | 短剧代码已删除 |
| `Lite.comicEnabled` | false | 漫画（manga）隐藏 |
| `Lite.aiEnabled` | false | AI 阅读优化入口隐藏 |
| `Lite.pluginsEnabled` | false | 书源插件入口隐藏 |
| `Lite.syncEnabled` | false | 多端同步入口隐藏 |
| `Lite.themePackagesEnabled` | false | 主题包入口隐藏（未接入） |
| `Lite.blurEnabled` | false | 全局关闭模糊 |
| `Lite.reduceMotion` | true | 全局减弱动效 |
| `Lite.shelf3dEnabled` | false | 不渲染立体书架 |

`Lite.allowsKind()` 过滤内容类型（`manga` / `video` / `manju`），`Lite.allowsLabel()` 过滤分类文案（短剧 / 漫剧 / 视频 / 看剧 / 有声漫画）。

## 已落地的裁剪

### 1. 短剧整体删除

删除 91 个文件：`drama_page`、`player_page`（含 5 个 part）、`series_detail_page`、`cached_dramas_page`、`drama_download_*`、`video_player_chrome`、`widgets/player/`（36 个）、`widgets/series_detail/`（9 个）、`windows_hongguo_*`、`playlet_*`、`drama_feature_preferences` 等。

配套清理：
- 底部 dock 从 4 入口改为 3 入口（首页 / 书架 / 我的），`showDrama` 参数全部移除。
- 书架 tab 从 4 个减为 3 个（书架 / 浏览历史 / 已缓存），收藏 tab 及 `_CollectionTypeFilter` 删除。
- 设置页移除「短剧设置」整组、播放页布局、视频解码器、短剧离线缓存入口。
- 「我的」页离线缓存入口直接进小说缓存，不再弹类型选择。
- `api_client` 移除剧评 / 弹幕 / 热评 / 剧集详情 / 批量详情 / 相关剧集接口。
- 删除 177 个短剧专属测试，改写 12 个共享测试。

### 2. 去除模糊

- 新增 `lib/widgets/lite_backdrop.dart`：`Lite.blurEnabled` 为 false 时直接返回 child，连 `BackdropFilter` 的 saveLayer 都不创建。
- `GlassAppearance.of()` 在精简版下把 blur 归零，玻璃面板 / 滚动边缘 / 遮罩全部退化为纯色底板。
- 阅读器经典面板、浮动工具栏、主题背景图模糊全部走 `LiteBackdrop` 或开关判断。
- `classic_shell_dock` 的 `BackdropFilter` 直接删除。

### 3. 简化动效

- `PerformancePreferences.allows()` 在精简版下对所有特效返回 false（玻璃折射、背景模糊、边缘模糊、过渡动效、动态图标、立体书架）。
- `WenkuScope` 强制 `disableAnimations: true`。
- `MaterialApp.builder` 在根部包一层 `MediaQuery(disableAnimations: true)`，路由推入 / 弹出 / 页面切换全部直接落位。

### 4. 简化书架界面

- 删除书架类型筛选 chips（全部 / 小说 / 漫画 / 短剧 / 漫剧 / 听书）。
- 删除缓存页类型筛选与分组标题。
- `_effectiveMode` 强制平面版式：`shelfList` → `list`，`shelfGrid` → `grid`。
- 立体书架（`ArchiveFileCarousel`、`archive_shelf.dart`、`ArchiveShelfEntry`）整体删除。
- 视图弹层只保留「列表 / 宫格」与宫格密度，删除立体书架参数（最少本数、最多本数、重复填充）。

## 与上游合并

上游很活跃，合并时按下面规则处理：

1. **数据层不删**：`ShelfViewStore`、`BookShelfPreferences`、`shelf3d` 等持久化字段保留，只是不读取 / 不渲染。删掉会让每次合并都产生冲突。
2. **冲突文件**：`lib/main.dart`、`lib/pages/settings_page.dart`、`lib/pages/library_*.dart`、`lib/widgets/shell_dock.dart`。处理方式是取上游内容，再把手写的 `Lite.*` 条件包回去。
3. **已删除文件的上游改动**：直接忽略（短剧相关），不要尝试合并回来。

## 测试

`test/flutter_test_config.dart` 统一调用 `Lite.debugForceFullFeatures()`，让上游测试跑完整功能（漫画 / AI / 同步等）。短剧测试已删除，无法恢复。

```bash
flutter analyze --no-pub
flutter test --no-pub
```
