<p align="center">
  <img src="assets/images/app_logo.webp" width="110" alt="番茄阅读器lite">
</p>

<h1 align="center">番茄阅读器lite</h1>

<p align="center">
  <strong>只留阅读本身。</strong><br>
  小说 · 听书
</p>

<p align="center">
  <a href="https://github.com/xieani090612/novel-sound-lite/releases/latest"><img src="https://img.shields.io/github/v/release/xieani090612/novel-sound-lite?label=Release&color=E89B35" alt="最新版本"></a>
  <img src="https://img.shields.io/badge/Android-7.0%2B-087E8B" alt="Android 7.0+">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPL--3.0-blue" alt="GPL-3.0"></a>
</p>

<p align="center">
  <a href="#这是什么">这是什么</a> ·
  <a href="#下载安装">下载安装</a> ·
  <a href="#和原版的区别">和原版的区别</a> ·
  <a href="#自己构建">自己构建</a> ·
  <a href="LITE.md">裁剪细节</a>
</p>

> **注意**：精简版代码在 [`lite`](https://github.com/xieani090612/novel-sound-lite/tree/lite) 分支。
> `master` 只跟随上游，不包含精简改动。下载请用 [Releases](https://github.com/xieani090612/novel-sound-lite/releases)。

---

## 这是什么

[什锦铺](https://github.com/ch6vip/novel-sound) 的精简分支，作者 ch6vip。

原版把小说、听书、短剧、漫剧、漫画聚在一起。这个分支反过来做减法：**只留小说和听书**，把其余功能从代码里删掉，而不是藏起来。

删掉的东西：

- 短剧、漫剧、视频（播放器、剧集详情、弹幕、剧评、下载队列，约 91 个文件）
- 漫画（阅读器、详情页入口、首页分类）
- AI 阅读优化、AI 校对、AI 导出
- 阅读热力图（只保留阅读时间统计）
- 背景模糊、玻璃折射、大部分过渡动效
- 书架的立体书架与类型筛选
- 阅读器的高级设置（底部工具栏定制、触摸距离微调等）

留下的东西：

- 小说阅读：在线书目、TXT / EPUB 导入、正文替换、段评、书签、笔记
- 听书：智能朗读、真人有声书、倍速、定时、后台播放
- 书架：分组、排序、筛选、离线缓存、阅读统计

目标很简单：**装到老手机上不卡，打开就能看书。**

## 下载安装

去 [Releases](https://github.com/xieani090612/novel-sound-lite/releases) 下载。

| 文件 | 适用机型 | 大小 |
| --- | --- | --- |
| `tomato-reader-lite-arm64-v8a.apk` | 2018 年后的绝大多数手机（首选） | ≈29 MB |
| `tomato-reader-lite-armeabi-v7a.apk` | 老机型、32 位系统 | ≈28 MB |

- **系统要求**：Android 7.0（API 24）及以上
- **签名**：自签证书 `CN=ShiJinPu Lite`，后续版本可以直接覆盖升级
- 与官方什锦铺签名不同，**安装前请先卸载官方版**

不确定选哪个就装 `arm64-v8a`。

## 和原版的区别

| | 原版什锦铺 | 番茄阅读器lite |
| --- | --- | --- |
| 小说阅读 | ✅ | ✅ |
| 听书（智能朗读 / 有声书） | ✅ | ✅ |
| 书架 · 离线缓存 · 阅读统计 | ✅ | ✅ |
| 短剧 / 漫剧 / 视频 | ✅ | ❌ 已删除 |
| 漫画 | ✅ | ❌ 已删除 |
| AI 阅读优化 / 校对 / 导出 | ✅ | ❌ 已删除 |
| 阅读热力图 | ✅ | ❌ 已删除 |
| 书源插件 / 多端同步 | ✅ | ❌ 入口关闭 |
| 本地朗读（系统 TTS） | ✅ 默认开启 | ⚠️ 默认关闭 |
| 背景模糊 / 玻璃折射 | ✅ | ❌ 全部关闭 |
| 立体书架 | ✅ | ❌ 已删除 |
| 过渡动效 | ✅ | ❌ 大幅简化 |
| Windows / iOS / macOS / Linux | ✅ | ❌ 只构建 Android |

**数据层没有删**：书架、阅读进度、听书记录、离线缓存的存储结构和原版一致。从原版迁移过来时，本地数据可以继续用（短剧缓存除外）。

## 自己构建

需要 Flutter SDK（Dart 3.12+）和 Android SDK。

```bash
flutter pub get

# 两个 ABI 都出（默认精简版）
flutter build apk --release --target-platform android-arm,android-arm64 --split-per-abi

# 只出 64 位
flutter build apk --release --target-platform android-arm64
```

`prebuilt/core/` 里已经带了 arm64-v8a 和 armeabi-v7a 的预编译核心，不需要另外准备。

想切回完整功能（短剧除外，代码已删）：

```bash
flutter build apk --release --dart-define=LITE=false
```

## 项目结构

```
lib/lite/lite_features.dart   裁剪开关的唯一入口
LITE.md                       裁剪范围、构建方式、合并上游的冲突点
```

所有裁剪都通过 `Lite.*` 开关控制，方便跟上游合并时重新套用。

## 分支

- `lite` — 精简版，日常开发在这里
- `master` — 跟随上游，只用来同步

## 致谢

界面与数据层来自 [什锦铺](https://github.com/ch6vip/novel-sound)（作者 ch6vip），本分支只做减法。

## 许可

[GPL-3.0](LICENSE)，与原版一致。
