import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fqapp/models/shelf_view_state.dart';
import 'package:fqapp/widgets/wenku/book_collection_layout.dart';
import 'package:fqapp/widgets/wenku/shelf_options_sheet.dart';
import 'package:fqapp/widgets/wenku/wenku_glass.dart';
import 'package:fqapp/widgets/wenku/wenku_segments.dart';
import 'package:fqapp/widgets/wenku/wenku_theme.dart';

Widget _host(Widget child) => MaterialApp(
  theme: WenkuTheme.create(Brightness.light),
  home: Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: SizedBox(width: 360, child: child),
    ),
  ),
);

void main() {
  testWidgets('布局只提供列表与宫格两种，并回传所选模式', (tester) async {
    final picked = <BookCollectionMode>[];
    await tester.pumpWidget(
      _host(
        ShelfViewOptions(
          mode: BookCollectionMode.list,
          onModeChanged: picked.add,
          density: const BookGridDensity.auto(),
          onDensityChanged: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    // 精简版没有立体书架：只出现 list / grid 两个选项。
    expect(
      find.byKey(const ValueKey('collection-view-list')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('collection-view-grid')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('collection-view-shelf')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('collection-view-shelfGrid')),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey('collection-view-grid')));
    expect(picked, [BookCollectionMode.grid]);
  });

  testWidgets('持久化的立体版式落到平面版式后再回传', (tester) async {
    final picked = <BookCollectionMode>[];
    await tester.pumpWidget(
      _host(
        ShelfViewOptions(
          mode: BookCollectionMode.shelfGrid,
          onModeChanged: picked.add,
          density: const BookGridDensity.auto(),
          onDensityChanged: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('collection-view-list')));
    expect(picked, [BookCollectionMode.list]);
  });

  testWidgets('宫格模式显示四个封面密度 Key 并回传', (tester) async {
    final picked = <BookGridDensity>[];
    await tester.pumpWidget(
      _host(
        ShelfViewOptions(
          mode: BookCollectionMode.grid,
          onModeChanged: (_) {},
          density: const BookGridDensity.auto(),
          onDensityChanged: picked.add,
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final value in ['auto', 'small', 'medium', 'large']) {
      expect(find.byKey(ValueKey('grid-density-$value')), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('grid-density-medium')));
    expect(picked.single, const BookGridDensity.sized(BookGridSize.medium));
  });

  testWidgets('列表模式不显示封面密度', (tester) async {
    await tester.pumpWidget(
      _host(
        ShelfViewOptions(
          mode: BookCollectionMode.list,
          onModeChanged: (_) {},
          density: const BookGridDensity.auto(),
          onDensityChanged: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('grid-density-auto')), findsNothing);
  });

  testWidgets('筛选面板包含阅读状态、来源与排序', (tester) async {
    final sorts = <ShelfSort>[];
    await tester.pumpWidget(
      _host(
        ShelfFilterOptions(
          sort: ShelfSort.recentRead,
          reading: ShelfReadingFilter.all,
          source: ShelfSourceFilter.all,
          onSort: sorts.add,
          onReading: (_) {},
          onSource: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('阅读状态'), findsOneWidget);
    expect(find.text('书籍来源'), findsOneWidget);
    expect(find.text('排列顺序'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('shelf-filter-sort-title')));
    expect(sorts.single, ShelfSort.title);
  });

  testWidgets('缓存扫描未完成时来源里的已缓存不可选', (tester) async {
    await tester.pumpWidget(
      _host(
        ShelfFilterOptions(
          sort: ShelfSort.recentRead,
          reading: ShelfReadingFilter.all,
          source: ShelfSourceFilter.all,
          onSort: (_) {},
          onReading: (_) {},
          onSource: (_) {},
          cachedAvailable: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final cached = tester.widget<GlassTextButton>(
      find.byKey(const ValueKey('shelf-filter-source-cached')),
    );
    expect(cached.onPressed, isNull);
  });
}
