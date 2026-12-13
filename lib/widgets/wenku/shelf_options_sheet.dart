// Ported from Wenku8_Flutter (revision ebcd7f1):
//   lib/book_collection_view_options.dart -> ShelfViewOptions,
//                                            ShelfFilterOptions,
//                                            ShelfToggle, ShelfCountSetting
//   lib/book_grid_density_controls.dart   -> ShelfGridDensityOptions
//
// Mechanical substitutions for dependencies fqapp does not carry:
// - `app_ui.dart` AppText -> `src/app_text.dart`; ArchiveSection/ArchiveIcon ->
//   `wenku_archive.dart`/`wenku_icons.dart`; GlassTextButton/GlassIconButton ->
//   `wenku_glass.dart`; GlassChoiceGroup -> `wenku_segments.dart`.
// - `setting_menu.dart` GlassSettingMenu is not ported: the frozen shelf sheet
//   exposes the four modes, density, counts and repeat-fill only, so no
//   secondary anchored menu is needed.
// - `BookShelfContentPreferences` follow toggle is intentionally absent
//   (decisions #9: followCollection is fixed true and the UI never exposes it).
// - `showNovelFeedback` -> `shelf_feedback.dart`'s `showShelfFeedback`, which
//   inserts into the root Overlay so the notice stays visible above the sheet.
//
// fqapp additions:
// - `ShelfViewTarget` is the frozen three-target enum; `all` shows the four
//   modes, `shelf` shows only the upper-region preferences, `collection` shows
//   the list/grid toggle and density.
// - `ShelfCountSetting.inputKey` lets the page pin the text field's key.

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'book_collection_layout.dart';
import 'src/app_text.dart';
import 'wenku_archive.dart';
import 'wenku_glass.dart';
import 'wenku_icons.dart';
import 'wenku_reveal.dart';
import 'wenku_segments.dart';

/// Region-specific view sheets never change the other region's presentation.
/// Shared view controls for the shelf: layout and grid density.
class ShelfViewOptions extends StatelessWidget {
  const ShelfViewOptions({
    super.key,
    required this.mode,
    required this.onModeChanged,
    required this.density,
    required this.onDensityChanged,
    this.gridViewport,
  });
  final BookCollectionMode mode;
  final ValueChanged<BookCollectionMode> onModeChanged;
  final BookGridDensity density;
  final ValueChanged<BookGridDensity> onDensityChanged;
  final BookGridViewport? gridViewport;

  static IconData iconFor(BookCollectionMode mode) => switch (mode) {
    BookCollectionMode.list => CupertinoIcons.list_bullet,
    BookCollectionMode.shelfList => CupertinoIcons.rectangle_grid_1x2,
    BookCollectionMode.shelfGrid => CupertinoIcons.rectangle_grid_2x2,
    BookCollectionMode.grid => CupertinoIcons.square_grid_2x2,
  };

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      const ArchiveSection(title: '整体布局', code: 'COLLECTION / VIEW'),
      // 精简版只有列表 / 宫格两种版式：立体书架及其参数不再提供。
      GlassChoiceGroup<BookCollectionMode>(
        name: 'collection-view',
        label: '布局',
        value: mode.hasShelf
            ? (mode.isGrid ? BookCollectionMode.grid : BookCollectionMode.list)
            : mode,
        options: const {
          BookCollectionMode.list: '纯列表',
          BookCollectionMode.grid: '纯宫格',
        },
        optionName: (value) => value.storageValue,
        leading: (value) => ArchiveIcon(iconFor(value), size: 16),
        onChanged: onModeChanged,
      ),
      AnimatedOptionSection(
        expanded: mode.isGrid,
        child: ShelfGridDensityOptions(
          value: density,
          viewport: gridViewport,
          onChanged: onDensityChanged,
        ),
      ),
    ],
  );

}

/// Reading-state, source and sort filters for the shelf's lower collection.
class ShelfFilterOptions extends StatelessWidget {
  const ShelfFilterOptions({
    super.key,
    required this.sort,
    required this.reading,
    required this.source,
    required this.onSort,
    required this.onReading,
    required this.onSource,
    this.sourceOptions = const {
      'all': '全部',
      'local': '本地导入',
      'cached': '已缓存',
      'online': '在线收藏',
    },
    this.cachedAvailable = true,
  });
  final ShelfSort sort;
  final ShelfReadingFilter reading;
  final ShelfSourceFilter source;
  final ValueChanged<ShelfSort> onSort;
  final ValueChanged<ShelfReadingFilter> onReading;
  final ValueChanged<ShelfSourceFilter> onSource;
  final Map<String, String> sourceOptions;

  /// False while the offline-cache scan is running: the cached option stays
  /// visible but cannot be chosen.
  final bool cachedAvailable;

  @override
  Widget build(BuildContext context) {
    final sources = <ShelfSourceFilter, String>{};
    for (final entry in sourceOptions.entries) {
      final value = ShelfSourceFilter.tryParse(entry.key);
      if (value != null) sources[value] = entry.value;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const ArchiveSection(title: '筛选', code: 'LIBRARY / FILTER'),
        GlassChoiceGroup<ShelfReadingFilter>(
          name: 'shelf-filter-reading',
          label: '阅读状态',
          value: reading,
          options: const {
            ShelfReadingFilter.all: '全部',
            ShelfReadingFilter.unread: '未读',
            ShelfReadingFilter.reading: '阅读中',
            ShelfReadingFilter.finished: '已读完',
          },
          optionName: (value) => value.storageValue,
          onChanged: onReading,
        ),
        if (sources.isNotEmpty)
          GlassChoiceGroup<ShelfSourceFilter>(
            name: 'shelf-filter-source',
            label: '书籍来源',
            value: source,
            options: sources,
            optionName: (value) => value.storageValue,
            disabledOptions: cachedAvailable
                ? const {}
                : const {ShelfSourceFilter.cached},
            onChanged: onSource,
          ),
        GlassChoiceGroup<ShelfSort>(
          name: 'shelf-filter-sort',
          label: '排列顺序',
          value: sort,
          options: const {
            ShelfSort.recentRead: '最近阅读',
            ShelfSort.recentAdded: '最近加入',
            ShelfSort.title: '书名',
          },
          optionName: (value) => value.storageValue,
          onChanged: onSort,
        ),
      ],
    );
  }
}

/// Cover-size presets for the grid modes.
class ShelfGridDensityOptions extends StatelessWidget {
  const ShelfGridDensityOptions({
    super.key,
    required this.value,
    required this.onChanged,
    this.viewport,
  });
  final BookGridDensity value;
  final ValueChanged<BookGridDensity> onChanged;
  final BookGridViewport? viewport;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Padding(
        padding: EdgeInsets.only(top: 14, bottom: 4),
        child: AppText(
          '封面大小',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      Wrap(
        spacing: 8,
        children: [
          for (final preset in const [
            BookGridDensity.auto(),
            BookGridDensity.sized(BookGridSize.small),
            BookGridDensity.sized(BookGridSize.medium),
            BookGridDensity.sized(BookGridSize.large),
          ])
            Semantics(
              selected: value == preset,
              inMutuallyExclusiveGroup: true,
              child: GlassTextButton(
                key: ValueKey('grid-density-${preset.value}'),
                compact: true,
                selected: value == preset,
                onPressed: () => onChanged(preset),
                child: AppText(
                  preset.label,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ),
        ],
      ),
    ],
  );
}
