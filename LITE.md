# 精简版（lite 分支）

本分支是 [什锦铺](https://github.com/ch6vip/novel-sound) 的个人精简版，目标：

- **只发 Android**。
- 保留：首页、搜索、书架、TXT/EPUB 阅读、听书（系统朗读 + 有声书）、离线缓存、本地备份恢复。
- 去掉：短剧 / 漫剧 / 视频流、漫画、AI 阅读优化、书源插件、多端同步、主题包、桌面端外壳。

## 裁剪入口

所有开关集中在 [`lib/lite/lite_features.dart`](lib/lite/lite_features.dart)：

| 开关 | 控制的功能 | 当前状态 |
| --- | --- | --- |
| `kLiteBuild` | 编译期总开关，`--dart-define=LITE=false` 切回完整版 | 已落地 |
| `Lite.dramaEnabled` | 短剧 / 漫剧 / 视频流 | 已落地（复用上游关闭路径） |
| `Lite.comicEnabled` | 漫画（`manga` 类目） | 已落地（搜索 / 详情过滤） |
| `Lite.aiEnabled` | AI 阅读优化 | 已隐藏设置入口 |
| `Lite.pluginsEnabled` | 书源插件 | 已隐藏设置入口 |
| `Lite.syncEnabled` | 多端同步 | 已隐藏设置入口 |
| `Lite.themePackagesEnabled` | 主题包 / 主题库 | **未接入** |
| `Lite.desktopEnabled` | 桌面端外壳 | 未接入（Android 构建本来就编译不到） |

> 约定 1：裁剪只改「入口与默认值」，不删数据层。数据层删掉后每次合并上游都会撞大范围冲突，得不偿失。
>
> 约定 2：开关是**运行时 getter**，不是 const。原因是上游 500 多个测试按完整功能写死
> （设置页必须有「短剧设置」、底部必须有四个入口），`test/flutter_test_config.dart`
> 里调用 `Lite.debugForceFullFeatures()` 让它们照常通过；正式构建仍然是精简版。

## 已落地的改动

1. **短剧默认关闭**（`services/drama_feature_preferences.dart`）
   上游本来就有完整的关闭路径：首页分类、卡片、排行、搜索类目、详情页入口、底部 tab
   都会跟着过滤，全仓 87 处引用。精简版直接把 `enabled` 钉成 `false`，并忽略历史保存值。

2. **漫画过滤**（`pages/search_page.dart`、`pages/detail_page.dart`）
   `manga` 类目不进入搜索结果、不能进详情。阅读器 / 缓存里的旧漫画仍可打开，属于
   已知遗留（见下）。

3. **设置项隐藏**（`pages/settings_page.dart`）
   AI 阅读优化、短剧设置、多端同步、书源插件四类入口在精简版不出现。

4. **CI 只跑 Android**（`.github/workflows/android-apk.yml`）
   `push.branches` 增加 `lite`，推上去就跑 `flutter analyze` + 测试分片 + 出 APK。

5. **测试兼容**（`test/flutter_test_config.dart`）
   测试统一按完整功能运行，上游测试不用改；精简版自己的测试可以调用
   `Lite.debugForceFullFeatures()` 之前的状态来验证裁剪结果。

## 下一轮要做

- [ ] 主题包入口：`pages/theme_page.dart` 的「导入主题包 / 主题库」按 `Lite.themePackagesEnabled` 隐藏。
- [ ] 漫画遗留：`pages/cached_book_reader.dart`、`pages/comic_reader_page.dart` 的入口与缓存列表。
- [ ] 真正减重：`lib/services/ai_reading/`（11.5k 行）、`lib/pages/ai_reading/`（11.3k 行）、
      `services/sync/`、`pages/plugin_*`、`services/plugin_*` 在确认不再合并上游对应提交后整块删除。
- [ ] 平台目录：`ios/`、`windows/`、`linux/`、`macos/`、`packaging/arch/` 与
      `ios.yml`、`ios-plugin-verify.yml`、`linux.yml`、`macos.yml`、`windows.yml` 删除。
      注意这一步会跟上游冲突（上游仍在维护这些目录），建议放到最后、单独一个提交。
- [ ] 应用名改为「什锦铺 Lite」，`versionName` 加后缀，便于和原版区分。
      **不要改 `applicationId`**：预编译核心里的 JNI 符号绑定 `com.fqapp.fqapp`，改了会加载失败。
- [ ] 图标、README、`pubspec.yaml` 的 description 换成精简版说法。

## 构建

CI（推荐，手机上不用装工具链）：

1. 推送到 `lite` 分支。
2. GitHub Actions → Android APK → Artifacts 取 APK。
3. fork 里拿不到上游的签名 secrets，构建会自动降级成未签名包；要直接装手机，
   需要本地签名，或在仓库 Settings → Secrets 里配自己的 keystore。

本地构建（需要 Flutter 3.50.0 / Dart ^3.12.2 / Android SDK）：

```bash
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter build apk --release --dart-define=LITE=true
```

`--dart-define=LITE=false` 可以临时构建完整功能版做对照，不用切换分支。

## 合并上游

```bash
git remote add upstream https://github.com/ch6vip/novel-sound.git   # 只需一次
git fetch upstream
git merge upstream/master
```

预期冲突点（都很小）：

- `lib/pages/settings_page.dart`：被 `if (Lite.xxxEnabled)` 包起来的设置项。
- `lib/pages/search_page.dart` / `lib/pages/detail_page.dart`：`liteAllowsKind(...)` 串联处。
- `lib/services/drama_feature_preferences.dart`：`load()` 里的精简版短路。
- `.github/workflows/android-apk.yml`：`branches` 列表。

冲突处理原则：上游改了内容就取上游，再把手写的 `Lite.*` 条件包回去。
