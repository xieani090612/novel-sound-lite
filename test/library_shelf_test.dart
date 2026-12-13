import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fqapp/models/media_item.dart';
import 'package:fqapp/pages/detail_page.dart';
import 'package:fqapp/pages/home_page.dart';
import 'package:fqapp/pages/home_provider.dart';
import 'package:fqapp/pages/library_page.dart';
import 'package:fqapp/pages/library_cached_view.dart';
import 'package:fqapp/pages/reader_page.dart';
import 'package:fqapp/services/book_open_preferences.dart';
import 'package:fqapp/services/api_client.dart';
import 'package:fqapp/services/chapter_cache_store.dart';
import 'package:fqapp/services/connectivity_status.dart';
import 'package:fqapp/services/library_store.dart';
import 'package:fqapp/services/reader_underline_store.dart';
import 'package:fqapp/services/secure_key_provider.dart';
import 'package:fqapp/services/shelf_store.dart';
import 'package:fqapp/services/shelf_view_store.dart';
import 'package:fqapp/services/shell_visibility.dart';
import 'package:fqapp/widgets/home/home_reading_row.dart';
import 'package:fqapp/widgets/lazy_indexed_stack.dart';
import 'package:fqapp/widgets/shelf/book_collection_tiles.dart';
import 'package:fqapp/widgets/wenku/wenku_reveal.dart';

import 'support/fakes.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const secureStorage = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );
  late Directory directory;

  setUp(() async {
    // These fixtures use plaintext boxes; an absent native store must not
    // depend on the key provider's wall-clock retry cooldown.
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      secureStorage,
      (_) => throw PlatformException(code: 'unavailable'),
    );
    SecureKeyProvider.instance.resetForTest();
    final underlineHiveReady = ReaderUnderlineStore.hiveReady;
    addTearDown(() {
      binding.defaultBinaryMessenger.setMockMethodCallHandler(
        secureStorage,
        null,
      );
      SecureKeyProvider.instance.resetForTest();
      ReaderUnderlineStore.hiveReady = underlineHiveReady;
    });
    // Interaction tests use the plain list so every row is mounted without
    // scrolling past the 3D carousel; the default shelfList mode is asserted
    // explicitly in the four-mode test.
    setSingleChapterPrefs({'shelfLayout': 'list'});
    ShelfViewStore.instance.resetForTest();
    directory = await Directory.systemTemp.createTemp('fqapp-shelf-test-');
    Hive.init(directory.path);
    await LibraryStore.instance.init();
    await ShelfStore.instance.init();
    // Shelf/navigation fixtures do not initialize annotation storage. Keep
    // its lazy I/O and singleton queue out of the widget fake-async zone.
    ReaderUnderlineStore.hiveReady = false;
  });

  tearDown(() async {
    // A page that is still mounted keeps listeners on the boxes, which can stop
    // Hive.close() from ever settling. The widget tests unmount first (they
    // register their own addTearDown); this bound is the backstop so a run can
    // never end up hanging forever.
    await Hive.close().timeout(
      const Duration(seconds: 10),
      onTimeout: () => const <void>[],
    );
    try {
      await directory.delete(recursive: true);
    } catch (_) {
      // Temp dirs live under the system temp folder; a failed cleanup is noise.
    }
  });

  group('ShelfStore', () {
    test('加入的条目按加入时间倒序返回并保留卡片字段', () async {
      final store = ShelfStore.instance;
      await store.add(_item('first', title: '第一本'));
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await store.add(_item('second', title: '第二本'));

      final records = store.records();
      expect(records.map((record) => record.item.id), ['second', 'first']);
      expect(records.first.item.title, '第二本');
      expect(records.first.item.kind, 'book');
      expect(records.first.addedAt.isAfter(records.last.addedAt), isTrue);
      expect(store.contains('book', 'first'), isTrue);
      expect(store.containsItem(_item('missing')), isFalse);
    });

    test('toggle 在加入与移出之间切换，removeKeys 只删指定条目', () async {
      final store = ShelfStore.instance;
      expect(await store.toggle(_item('a')), isTrue);
      expect(store.containsItem(_item('a')), isTrue);
      expect(await store.toggle(_item('a')), isFalse);
      expect(store.records(), isEmpty);

      await store.add(_item('a'));
      await store.add(_item('b'));
      await store.removeKeys([ShelfStore.keyOf(_item('a'))]);
      expect(store.records().map((record) => record.item.id), ['b']);
      await store.clear();
      expect(store.records(), isEmpty);
    });

    test('短剧用剧集 ID 作为书架 key，同一部剧只存一条', () async {
      final store = ShelfStore.instance;
      await store.add(_item('episode-1', kind: 'video', seriesId: 'series-9'));
      await store.add(_item('episode-2', kind: 'video', seriesId: 'series-9'));
      expect(store.records(), hasLength(1));
      expect(
        ShelfStore.keyOf(_item('x', kind: 'video', seriesId: 'series-9')),
        ShelfStore.keyFor('video', 'series-9'),
      );
    });

    test('损坏的记录不会带崩书架', () async {
      final box = Hive.box<dynamic>(ShelfStore.boxName);
      await box.put('broken', 'not a record');
      await box.put('half', {'title': '只有标题'});
      final records = ShelfStore.instance.records();
      expect(records, hasLength(1));
      expect(records.single.item.title, '只有标题');
    });
  });

  group('LibraryPage', () {
  group('离线缓存扫描状态', () {
    testWidgets('#527 首次挂载共用进行中的扫描且只构建一次历史快照', (tester) async {
      addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
      final pending = Completer<List<CachedBookSummary>>();
      var scans = 0;
      final cache = _ScanCache(() {
        scans++;
        return pending.future;
      });
      await tester.runAsync(() async {
        await ShelfStore.instance.add(_item('a', title: '甲书'));
        await LibraryStore.instance.addHistory({
          'id': 'a',
          'kind': 'book',
          'title': '甲书历史',
          'time': 1,
        });
      });
      LibraryStore.instance.historySnapshotBuilds = 0;
      await pumpReaderWidget(tester, _app(cache: cache));
      await pumpReaderAndSettle(tester);
      final pendingScans = scans;
      final pendingSnapshots = LibraryStore.instance.historySnapshotBuilds;
      pending.complete(const []);
      await pumpReaderAndSettle(tester);
      final snapshots = LibraryStore.instance.historySnapshotBuilds;
      // ignore: avoid_print
      print(
        '#527 first mount: scans=$pendingScans, '
        'snapshots before/after scan=$pendingSnapshots/$snapshots',
      );
      expect(pendingScans, 1);
      expect(snapshots, 1);

      await tester.runAsync(
        () => LibraryStore.instance.addHistory({
          'id': 'a',
          'kind': 'book',
          'title': '更新的历史',
          'time': 2,
        }),
      );
      await pumpReaderAndSettle(tester);
      expect(LibraryStore.instance.historySnapshotBuilds, snapshots + 1);
      await tester.tap(find.text('浏览历史'));
      await pumpReaderAndSettle(tester);
      expect(
        tester
            .widget<ShelfNovelRow>(
              find.byKey(const ValueKey('shelf-book-book:a')),
            )
            .item
            .title,
        '更新的历史',
      );
    });

    testWidgets('#527 隐藏期间不构建历史快照，首次显示读取最新历史', (tester) async {
      final previous = shellVisibleTab.value;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        shellVisibleTab.value = previous;
      });
      shellVisibleTab.value = 0;
      LibraryStore.instance.historySnapshotBuilds = 0;
      await pumpReaderWidget(tester, _app(cache: _ScanCache(() async => [])));
      await pumpReaderAndSettle(tester);
      final hiddenSnapshots = LibraryStore.instance.historySnapshotBuilds;
      await tester.runAsync(
        () => LibraryStore.instance.addHistory({
          'id': 'hidden',
          'kind': 'book',
          'title': '隐藏时新增的历史',
          'time': 3,
        }),
      );
      await pumpReaderAndSettle(tester);
      shellVisibleTab.value = 2;
      await pumpReaderAndSettle(tester);
      final shownSnapshots = LibraryStore.instance.historySnapshotBuilds;
      // ignore: avoid_print
      print('#527 hidden/shown snapshots=$hiddenSnapshots/$shownSnapshots');
      expect(hiddenSnapshots, 0);
      expect(shownSnapshots, 1);
      await tester.tap(find.text('浏览历史'));
      await pumpReaderAndSettle(tester);
      expect(
        tester
            .widget<ShelfNovelRow>(
              find.byKey(const ValueKey('shelf-book-book:hidden')),
            )
            .item
            .title,
        '隐藏时新增的历史',
      );

      shellVisibleTab.value = 0;
      await tester.runAsync(
        () => LibraryStore.instance.addHistory({
          'id': 'hidden',
          'kind': 'book',
          'title': '再次隐藏后更新',
          'time': 4,
        }),
      );
      await pumpReaderAndSettle(tester);
      expect(LibraryStore.instance.historySnapshotBuilds, shownSnapshots);
      shellVisibleTab.value = 2;
      await pumpReaderAndSettle(tester);
      expect(LibraryStore.instance.historySnapshotBuilds, shownSnapshots + 1);
      expect(
        tester
            .widget<ShelfNovelRow>(
              find.byKey(const ValueKey('shelf-book-book:hidden')),
            )
            .item
            .title,
        '再次隐藏后更新',
      );
    });

    testWidgets('#527 扫描失败后再次显示可以重试，进行中的重试仍只扫一次', (tester) async {
      final previous = shellVisibleTab.value;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        shellVisibleTab.value = previous;
      });
      shellVisibleTab.value = 2;
      final retry = Completer<List<CachedBookSummary>>();
      var scans = 0;
      final cache = _ScanCache(() {
        scans++;
        return scans == 1
            ? Future.error(StateError('scan failed'))
            : retry.future;
      });
      await pumpReaderWidget(tester, _app(cache: cache));
      await pumpReaderAndSettle(tester);
      expect(scans, 1);
      expect(find.text('离线缓存暂不可用'), findsOneWidget);
      shellVisibleTab.value = 0;
      shellVisibleTab.value = 2;
      await tester.pump();
      expect(scans, 2);
      shellVisibleTab.value = 0;
      shellVisibleTab.value = 2;
      await tester.pump();
      expect(scans, 2);
      retry.complete(const []);
      await pumpReaderAndSettle(tester);
      expect(find.text('离线缓存暂不可用'), findsNothing);
      expect(find.text('正在检查离线缓存…'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('扫描未完成时显示「正在检查离线缓存…」', (tester) async {
      addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
      final pending = Completer<List<CachedBookSummary>>();
      await tester.runAsync(() async {
        await ShelfStore.instance.add(_item('a', title: '甲书'));
      });
      await pumpReaderWidget(
        tester,
        _app(cache: _ScanCache(() => pending.future)),
      );
      await tester.pump();
      expect(find.text('正在检查离线缓存…'), findsOneWidget);

      pending.complete(const []);
      await pumpReaderAndSettle(tester);
      expect(find.text('正在检查离线缓存…'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('扫描失败时显示「离线缓存暂不可用」', (tester) async {
      addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
      await tester.runAsync(() async {
        await ShelfStore.instance.add(_item('a', title: '甲书'));
      });
      await pumpReaderWidget(
        tester,
        _app(cache: _ScanCache(() async => throw StateError('cache broken'))),
      );
      for (var attempt = 0; attempt < 10; attempt++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(find.text('离线缓存暂不可用'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('最近阅读缓存直达', () {
    testWidgets('#527 连点五次只开一层阅读器，返回后可以再次打开', (tester) async {
      addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
      BookOpenPreferences.instance.resetForTest();
      final cache = _DelayedOpenCache();
      final book = CachedBook(
        id: 'rapid',
        title: '连续点击的书',
        chapters: [Chapter(itemId: '1', title: '第一章', volumeName: '')],
      );
      await cache.saveBook(book);
      await cache.write(
        bookId: 'rapid',
        chapterId: '1',
        title: '第一章',
        text: '连续点击测试正文。',
      );
      await tester.runAsync(
        () => ShelfStore.instance.add(_item('rapid', title: book.title)),
      );
      final observer = _OpenRouteCounter();
      await pumpReaderWidget(
        tester,
        MaterialApp(
          navigatorObservers: [observer],
          home: LibraryPage(
            cacheStore: cache,
            readerStore: MemoryReaderStore(
              entry: {
                'id': 'rapid',
                'kind': 'book',
                'chapterId': '1',
                'episode': 0,
              },
            ),
          ),
        ),
      );
      await pumpReaderAndSettle(tester);
      final row = find.byKey(const ValueKey('shelf-book-book:rapid'));
      for (var tap = 0; tap < 5; tap++) {
        await tester.tap(row);
        await tester.pump();
      }
      cache.pending.complete(book);
      await pumpReaderAndSettle(tester);
      final readers = find
          .byType(ReaderPage, skipOffstage: false)
          .evaluate()
          .length;
      // ignore: avoid_print
      print(
        '#527 rapid taps: cache lookups=${cache.lookups}, '
        'route pushes=${observer.pushes}, reader layers=$readers',
      );
      expect(observer.pushes, 1);
      expect(readers, 1);
      expect(cache.lookups, 1);
      Navigator.of(tester.element(find.byType(ReaderPage))).pop();
      await pumpReaderAndSettle(tester);
      expect(find.byType(ReaderPage, skipOffstage: false), findsNothing);
      await tester.tap(row);
      await pumpReaderAndSettle(tester);
      expect(observer.pushes, 2);
      expect(find.byType(ReaderPage, skipOffstage: false), findsOneWidget);
      expect(tester.takeException(), isNull);
      await pumpReaderWidget(tester, const SizedBox.shrink());
    });

    for (final entry in ['首页', '书架']) {
      testWidgets('$entry 缓存续读不经过详情或网络探测，并恢复原章节位置', (tester) async {
        addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
        setSingleChapterPrefs({
          'reader_page_mode': 'scroll',
          'shelfLayout': 'list',
        });
        ShelfViewStore.instance.resetForTest();
        BookOpenPreferences.instance.resetForTest();
        final saved = <String, dynamic>{
          'id': 'recent-book',
          'title': '最近读过的书',
          'kind': 'book',
          'chapterId': '2',
          'episode': 0, // 稳定章节 ID 优先于旧下标。
          'position': 300.0,
          'maxScroll': 900.0,
          'progress': 1 / 9,
          'time': DateTime.now().millisecondsSinceEpoch,
        };
        await tester.runAsync(() async {
          await ShelfStore.instance.add(_item('recent-book', title: '最近读过的书'));
          await LibraryStore.instance.addHistory(saved);
        });
        final cache = MemoryChapterCache();
        await cache.saveBook(
          CachedBook(
            id: 'recent-book',
            title: '缓存书名',
            chapters: [
              Chapter(itemId: '1', title: '第一章', volumeName: ''),
              Chapter(itemId: '2', title: '第二章', volumeName: ''),
            ],
          ),
        );
        for (final id in ['1', '2']) {
          await cache.write(
            bookId: 'recent-book',
            chapterId: id,
            title: '章节$id',
            text: List.filled(80, '这是第$id 章缓存正文，用于验证恢复阅读位置。').join('\n\n'),
          );
        }
        final readerStore = MemoryReaderStore(entry: saved);
        var connectivityChecks = 0;
        await pumpReaderWidget(
          tester,
          entry == '书架'
              ? _app(
                  cache: cache,
                  readerStore: readerStore,
                  connectivity: () async {
                    connectivityChecks++;
                    return (online: true, metered: false);
                  },
                )
              : ProviderScope(
                  overrides: [
                    homeProvider.overrideWith(
                      () => HomeNotifier(
                        homepageLoader:
                            ({
                              int tabType = 2,
                              int offset = 0,
                              String? sessionId,
                            }) async => HomepagePage(
                              items: [_item('recommendation', title: '推荐书')],
                              nextOffset: null,
                              sessionId: null,
                            ),
                        searchLoader: (query, {int page = 1}) async => [],
                      ),
                    ),
                  ],
                  child: MaterialApp(
                    home: HomePage(cacheStore: cache, readerStore: readerStore),
                  ),
                ),
        );
        await pumpReaderAndSettle(tester);
        // 首页把在读的书收进顶部「继续阅读」一行（书名和章节在同一段文案里），
        // 书架仍是带封面的条目；两边各自点进阅读页。
        final recent = entry == '书架'
            ? find.byKey(const ValueKey('shelf-book-book:recent-book'))
            : find.byType(HomeContinueRow);
        await tester.ensureVisible(recent);
        await pumpReaderAndSettle(tester);
        await tester.tap(recent);
        await pumpReaderAndSettle(tester);
        final reader = tester.widget<ReaderPage>(find.byType(ReaderPage));
        expect(reader.startIndex, 1);
        expect(reader.title, '最近读过的书');
        expect(reader.localOnly, isFalse);
        expect(find.byType(DetailPage, skipOffstage: false), findsNothing);
        expect(connectivityChecks, 0);
        final controller = tester
            .widget<ListView>(
              find.descendant(
                of: find.byType(ReaderPage),
                matching: find.byType(ListView),
              ),
            )
            .controller!;
        expect(controller.offset, greaterThan(0));
        expect(readerStore.entry?['chapterId'], '2');
        expect(readerStore.entry?['position'], controller.offset);
        expect(
          controller.offset / controller.position.maxScrollExtent,
          closeTo(1 / 3, .01),
        );
        await pumpReaderWidget(tester, const SizedBox.shrink());
      });
    }

    testWidgets('关闭书架直读时即使有最近章节缓存也先看详情', (tester) async {
      addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
      BookOpenPreferences.instance.resetForTest();
      await BookOpenPreferences.instance.setShelfDirectReader(false);
      await tester.runAsync(
        () => ShelfStore.instance.add(_item('cached', title: '有缓存的书')),
      );
      final cache = MemoryChapterCache();
      await cache.write(
        bookId: 'cached',
        chapterId: '1',
        title: '第一章',
        text: '缓存正文',
      );
      await pumpReaderWidget(
        tester,
        _app(
          cache: cache,
          readerStore: MemoryReaderStore(entry: {'chapterId': '1'}),
          connectivity: () async => (online: true, metered: false),
        ),
      );
      await pumpReaderAndSettle(tester);
      await tester.tap(find.byKey(const ValueKey('shelf-book-book:cached')));
      await tester.pump();
      await tester.pump();
      expect(find.byType(ReaderPage, skipOffstage: false), findsNothing);
      expect(
        tester.widget<DetailPage>(find.byType(DetailPage)).autoOpenReader,
        isFalse,
      );
      await pumpReaderWidget(tester, const SizedBox.shrink());
    });
  });

  group('书架离线直读', () {
    testWidgets('导入章节的小说开启自动续读，普通书籍仍走原入口', (tester) async {
      await tester.runAsync(() async {
        await ShelfStore.instance.add(_item('101', title: '已导入的小说'));
        await LibraryStore.instance.mergeFanqie([
          {
            'id': '101',
            'bookId': '101',
            'kind': 'book',
            'time': 100,
            'chapterId': '202',
            'episode': 1,
            'fanqieImported': true,
          },
        ]);
      });
      await pumpReaderWidget(
        tester,
        _app(
          cache: MemoryChapterCache(),
          connectivity: () async => (online: false, metered: false),
        ),
      );
      await pumpReaderAndSettle(tester);
      await tester.tap(find.byKey(const ValueKey('shelf-book-book:101')));
      await tester.pump();
      await tester.pump();
      final detail = tester.widget<DetailPage>(find.byType(DetailPage));
      expect(detail.autoOpenReader, true);
      expect(detail.item.id, '101');
      expect(
        (await LibraryStore.instance.historyEntry('101'))?['chapterId'],
        '202',
      );
      await pumpReaderWidget(tester, const SizedBox.shrink());
    });

    testWidgets('普通书籍默认直达阅读器，关掉书架开关后停在详情页', (tester) async {
      await tester.runAsync(() async {
        await ShelfStore.instance.add(_item('plain', title: '普通小说'));
      });
      // 页面与偏好都是进程级单例：先回到默认值再走一遍设置。
      BookOpenPreferences.instance.resetForTest();
      Future<void> openPlainBook() async {
        await pumpReaderWidget(
          tester,
          _app(
            cache: MemoryChapterCache(),
            connectivity: () async => (online: false, metered: false),
          ),
        );
        await pumpReaderAndSettle(tester);
        await tester.tap(find.byKey(const ValueKey('shelf-book-book:plain')));
        // 详情页停在加载态（转圈动画不会停），所以等 DetailPage 建出来而不是
        // pumpAndSettle；openBookDetail 先 await 偏好加载，需要真实事件循环的回合。
        for (
          var attempt = 0;
          attempt < 20 &&
              find.byType(DetailPage, skipOffstage: false).evaluate().isEmpty;
          attempt++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
      }

      await openPlainBook();
      expect(
        tester
            .widget<DetailPage>(find.byType(DetailPage, skipOffstage: false))
            .autoOpenReader,
        isTrue,
      );
      await pumpReaderWidget(tester, const SizedBox.shrink());

      await BookOpenPreferences.instance.setShelfDirectReader(false);
      await openPlainBook();
      expect(
        tester
            .widget<DetailPage>(find.byType(DetailPage, skipOffstage: false))
            .autoOpenReader,
        isFalse,
      );
      await pumpReaderWidget(tester, const SizedBox.shrink());
    });

    testWidgets('冷启动读取书架直读偏好：关闭时宽屏信息栏显示「查看详情」', (tester) async {
      addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
      // 新进程：内存里还是默认 true，磁盘上用户已关掉书架直读。
      setSingleChapterPrefs({BookOpenPreferences.shelfKey: false});
      ShelfViewStore.instance.resetForTest();
      BookOpenPreferences.instance.resetForTest();
      await tester.runAsync(() async {
        await ShelfStore.instance.add(_item('wide', title: '宽屏的书'));
      });
      await tester.binding.setSurfaceSize(const Size(1000, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpReaderWidget(tester, _app(cache: MemoryChapterCache()));
      await pumpReaderAndSettle(tester);

      expect(find.byKey(const ValueKey('archive-shelf-wide')), findsOneWidget);
      expect(find.text('查看详情'), findsOneWidget);
      expect(find.text('继续阅读'), findsNothing);
      expect(find.text('开始阅读'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('无网且本地有缓存时，点书直接进阅读器而不是详情页', (tester) async {
      await tester.runAsync(() async {
        await ShelfStore.instance.add(_item('offline-book', title: '离线直读的书'));
      });
      final cache = MemoryChapterCache();
      await cache.write(
        bookId: 'offline-book',
        chapterId: '1',
        title: '第一章',
        text: '离线正文',
      );

      await pumpReaderWidget(
        tester,
        _app(
          cache: cache,
          connectivity: () async => (online: false, metered: false),
        ),
      );
      await pumpReaderAndSettle(tester);
      await tester.tap(
        find.byKey(const ValueKey('shelf-book-book:offline-book')),
      );
      await pumpReaderAndSettle(tester);
      expect(find.byType(ReaderPage, skipOffstage: false), findsOneWidget);
      // 详情页要联网取目录，离线时正是它把「已下载」变成读不了。
      expect(find.byType(DetailPage, skipOffstage: false), findsNothing);
      await pumpReaderWidget(tester, const SizedBox.shrink());
    });

    testWidgets('无网但没有缓存时，仍然走详情页', (tester) async {
      await tester.runAsync(() async {
        await ShelfStore.instance.add(_item('no-cache-book', title: '没缓存的书'));
      });

      await pumpReaderWidget(
        tester,
        _app(
          cache: MemoryChapterCache(),
          connectivity: () async => (online: false, metered: false),
        ),
      );
      await pumpReaderAndSettle(tester);
      await tester.tap(
        find.byKey(const ValueKey('shelf-book-book:no-cache-book')),
      );
      // 详情页会去联网取目录，测试宿主里必然失败；这里只验它被推了出来。
      await tester.pump();
      await tester.pump();
      expect(find.byType(DetailPage, skipOffstage: false), findsOneWidget);
      expect(find.byType(ReaderPage, skipOffstage: false), findsNothing);
      await pumpReaderWidget(tester, const SizedBox.shrink());
    });

    testWidgets('空书架给出「查看已缓存」入口', (tester) async {
      await pumpReaderWidget(tester, _app());
      await pumpReaderAndSettle(tester);
      expect(find.text('书架暂无书籍'), findsOneWidget);
      final entry = find.byKey(const Key('shelf-cached-books-button'));
      expect(entry, findsOneWidget);
      expect(
        find.descendant(of: entry, matching: find.text('查看已缓存')),
        findsOneWidget,
      );
      await tester.tap(entry);
      // 聚合视图直接挂在同一路由；给标签切换动画和存储读取各一次推进机会。
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
        if (find.byType(LibraryCachedView).evaluate().isNotEmpty) break;
      }
      expect(find.byType(LibraryCachedView), findsOneWidget);
      expect(find.text('书架暂无书籍'), findsNothing);
      await pumpReaderWidget(tester, const SizedBox.shrink());
    });
  });

  testWidgets('横向手势在书架一级 tab 之间切换', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));

    await pumpReaderWidget(tester, _app());
    await pumpReaderAndSettle(tester);
    expect(find.text('书架暂无书籍'), findsOneWidget);

    await tester.drag(find.byType(LibraryPage), const Offset(-240, 0));
    await pumpReaderAndSettle(tester);
    // 「浏览历史」的空态；书架的空态同时消失，说明确实换了 tab。
    expect(find.text('未找到相关内容'), findsOneWidget);
    expect(find.text('书架暂无书籍'), findsNothing);

    // 往右滑回到「书架」。
    await tester.drag(find.byType(LibraryPage), const Offset(240, 0));
    await pumpReaderAndSettle(tester);
    expect(find.text('书架暂无书籍'), findsOneWidget);
    // 已经在首个 tab 上继续右滑：边界，不环绕到「收藏」。
    await tester.drag(find.byType(LibraryPage), const Offset(240, 0));
    await pumpReaderAndSettle(tester);
    expect(find.text('书架暂无书籍'), findsOneWidget);

    await pumpReaderWidget(tester, const SizedBox.shrink());
  });
}

/// Waits out a write the *page* started itself (`ShelfStore.removeKeys`,
/// `LibraryStore.clearHistory`).
///
/// A `testWidgets` body runs inside a fake async zone: the page's `await` only
/// resumes when that zone flushes microtasks, while the Hive write it waits for
/// only finishes on the real event loop. Alternating a real turn
/// ([WidgetTester.runAsync]) with a [WidgetTester.pump] lets both halves make
/// progress instead of deadlocking on a single `await`.
Future<void> _settlePageWrite(
  WidgetTester tester,
  bool Function() finished,
) async {
  for (var attempt = 0; attempt < 50 && !finished(); attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  await pumpReaderAndSettle(tester);
}

/// Opens the view sheet and picks one of the four modes.
Future<void> _chooseMode(WidgetTester tester, String storageValue) async {
  await tester.tap(find.byKey(const Key('shelf-view')));
  await pumpReaderAndSettle(tester);
  await tester.tap(find.byKey(Key('collection-view-$storageValue')));
  await pumpReaderAndSettle(tester);
  // Close the sheet so the next selection starts from the page again.
  await tester.tapAt(const Offset(10, 10));
  await pumpReaderAndSettle(tester);
}

Widget _app({
  VoidCallback? onBrowse,
  VoidCallback? onFindDrama,
  ChapterCache? cache,
  ReaderStore? readerStore,
  Future<ConnectivityView> Function()? connectivity,
}) => MaterialApp(
  home: LibraryPage(
    onBrowse: onBrowse,
    onFindDrama: onFindDrama,
    cacheStore: cache,
    readerStore: readerStore,
    connectivity: connectivity,
  ),
);

MediaItem _item(
  String id, {
  String? title,
  String kind = 'book',
  String? seriesId,
}) => MediaItem(
  id: id,
  title: title ?? id,
  cover: '',
  author: '测试作者',
  badge: '',
  ep: '120',
  kind: kind,
  seriesId: seriesId,
);

/// A `ChapterCacheStore` whose catalogue scan the test controls, so the page's
/// pending/failed scan states can be observed without a real Hive box.
class _ScanCache extends ChapterCacheStore {
  _ScanCache(this.scan);

  final Future<List<CachedBookSummary>> Function() scan;

  @override
  Future<List<CachedBookSummary>> books() => scan();
}

class _DelayedOpenCache extends MemoryChapterCache {
  final pending = Completer<CachedBook?>();
  int lookups = 0;

  @override
  Future<CachedBook?> cachedBook(String bookId) {
    lookups++;
    return pending.future;
  }
}

class _OpenRouteCounter extends NavigatorObserver {
  int pushes = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) pushes++;
  }
}
