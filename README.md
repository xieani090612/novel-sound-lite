<p align="center">
  <img src="assets/images/app_logo.webp" width="120" alt="番茄阅读器lite">
</p>

<h1 align="center">番茄阅读器lite</h1>

<p align="center">
  <strong>只留阅读本身。</strong><br>
  小说 · 听书
</p>

<p align="center">
  <a href="https://github.com/xieani090612/novel-sound-lite/releases/latest"><img src="https://img.shields.io/github/v/release/xieani090612/novel-sound-lite?label=Release&color=E89B35" alt="最新版本"></a>
  <img src="https://img.shields.io/badge/Android-087E8B" alt="仅支持 Android">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPL--3.0-blue" alt="GPL-3.0 开源协议"></a>
</p>

<p align="center">
  <a href="#这是什么">这是什么</a> ·
  <a href="#下载安装">下载安装</a> ·
  <a href="#和原版有什么区别">和原版有什么区别</a> ·
  <a href="LITE.md">裁剪细节</a>
</p>

---

## 这是什么

番茄阅读器lite（[ch6vip/novel-sound](https://github.com/ch6vip/novel-sound)）的精简分支。

原版是小说 / 听书 / 短剧 / 漫剧 / 漫画的聚合客户端。这个分支只保留 **阅读** 这一件事：

- 短剧、漫剧、视频功能**整体从代码里删掉**，不是藏起来。
- 漫画整体删除，AI 阅读优化、书源插件、多端同步入口关闭。
- 阅读热力图删除，只保留阅读时间统计。
- 本地朗读（系统 TTS）默认关闭，开启后才使用。
- 去掉所有模糊效果和大部分过渡动效。
- 书架去掉类型筛选和立体书架，只留列表 / 宫格。

目标是：**装到老手机上不卡，打开就能看书。**

## 下载安装

去 [Releases](https://github.com/xieani090612/novel-sound-lite/releases) 下载 APK。

| 文件 | 适用机型 |
| --- | --- |
| `app-arm64-v8a-release.apk` | 绝大多数 2018 年后的手机（首选） |
| `app-armeabi-v7a-release.apk` | 老机型、32 位系统 |

两个都是正式包，装哪个都行。不确定就选 `arm64-v8a`。

> 如果安装时提示「与已安装的应用冲突」，先卸载原版什锦铺再装 —— 两个包的签名不同。

## 和原版有什么区别

| | 原版 | Lite |
| --- | --- | --- |
| 短剧 / 漫剧 / 视频 | ✅ | ❌ 已删除 |
| 漫画 | ✅ | ❌ 已删除 |
| 小说阅读 | ✅ | ✅ |
| 听书（TTS + 有声书） | ✅ | ✅ |
| AI 阅读优化 | ✅ | ❌ 已删除 |
| 阅读热力图 | ✅ | ❌ 已删除 |
| 书源插件 | ✅ | ❌ 隐藏 |
| 多端同步 | ✅ | ❌ 隐藏 |
| 背景模糊 / 玻璃折射 | ✅ | ❌ 全部关闭 |
| 立体书架 | ✅ | ❌ 已删除 |
| 过渡动效 | ✅ | ❌ 大幅简化 |
| Windows / iOS / macOS / Linux | ✅ | ❌ 只构建 Android |

数据层没有删：书架、阅读进度、听书记录、离线缓存的存储结构与原版一致。从原版迁移过来时，本地数据可以继续用（短剧缓存除外）。

## 主要功能

### 阅读

- 在线看番茄小说，也能导入 TXT / EPUB。
- 字体、字号、行距、页边距、翻页方式全部可调。
- 深色、纯黑、墨水屏模式。
- 正文替换（普通文本或正则）、段评、书签、笔记。

### 听书

- 智能朗读（服务端合成）与真人有声书；本地朗读（系统 TTS）需在设置里开启。
- 倍速、定时停止、后台播放、锁屏控制。
- 跟随翻页自动朗读。

### 书架

- 列表 / 宫格两种版式，可调宫格密度。
- 分类分组、排序、按阅读状态和来源筛选。
- 离线缓存管理、整本下载、阅读统计。

## 自己构建

需要 Flutter SDK（Dart 3.12+）和 Android SDK。

```bash
flutter pub get
flutter build apk --release --target-platform android-arm,android-arm64
```

只构建 64 位：

```bash
flutter build apk --release --target-platform android-arm64
```

`prebuilt/core/` 里已经带了两个 ABI 的预编译核心，不用另外准备。

想切回完整功能（短剧除外）：

```bash
flutter build apk --release --dart-define=LITE=false
```

## 分支说明

- `lite` — 精简版，日常开发在这里。
- `master` — 跟随上游，只用来同步。

跟上游同步的方式见 [LITE.md](LITE.md)。

## 致谢

界面与数据层来自 [什锦铺](https://github.com/ch6vip/novel-sound)（作者 ch6vip），本分支只做减法。

## 许可

[GPL-3.0](LICENSE)。与原版一致。
