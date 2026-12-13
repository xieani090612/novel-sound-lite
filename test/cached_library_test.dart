import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

import 'package:fqapp/models/media_item.dart';
import 'package:fqapp/services/audio_download_store.dart';
import 'package:fqapp/services/cached_library.dart';
import 'package:fqapp/services/chapter_cache_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late ChapterCacheStore novels;
  late HiveAudioDownloadStore audio;
  late CachedLibrary library;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('cached-library-');
    Hive.init(root.path);
    novels = ChapterCacheStore();
    audio = HiveAudioDownloadStore(directoryResolver: () async => root);
    library = CachedLibrary(novels: novels, audio: audio);
  });

  tearDown(() async {
    await Hive.close();
    await root.delete(recursive: true);
  });

  Future<void> novel() async {
    await novels.saveBook(
      CachedBook(
        id: 'same',
        title: '小说',
        chapters: [Chapter(itemId: 'n', title: '正文', volumeName: '')],
      ),
    );
    await novels.write(
      bookId: 'same',
      chapterId: 'n',
      title: '正文',
      text: '正文',
      pinned: true,
    );
  }

  Future<File> sound(String tone) async {
    final file = File('${(await audio.directory()).path}/a__$tone.m4a');
    await file.writeAsBytes(List.filled(32, 2));
    await audio.ensureBook(
      CachedAudioBook(
        bookId: 'same',
        title: '听书',
        cover: '',
        toneId: tone,
        chapters: [
          Chapter(itemId: 'not-cached', title: '', volumeName: ''),
          Chapter(itemId: 'a', title: '音频', volumeName: ''),
        ],
      ),
    );
    await audio.saveChapter(
      CachedAudioChapter(
        bookId: 'same',
        itemId: 'a',
        toneId: tone,
        title: '音频',
        index: 1,
        keyHex: '',
        bytes: 32,
        filePath: file.path,
        cachedAt: 1,
      ),
    );
    return file;
  }

  test(
    'merges novel and audio stores, keeping colliding media IDs and tones distinct',
    () async {
      await novel();
      await sound('one');
      await sound('two');
      final snapshot = await library.load();
      expect(
        snapshot.entries.map((e) => e.item.kind),
        unorderedEquals(['book', 'audio', 'audio']),
      );
      expect(snapshot.entries.map((e) => e.key).toSet(), hasLength(3));
      expect(snapshot.bytes, 6 + 32 + 32);
      expect(snapshot.entries.every((e) => e.cachedIds.length == 1), isTrue);
      expect(snapshot.entries.last.firstCachedIndex, 1);
      expect(
        snapshot.entries.firstWhere((e) => e.item.kind == 'book')
            .chapters
            .single
            .itemId,
        'n',
      );
    },
  );

  test(
    'filters missing and truncated files and cleans their original records',
    () async {
      final truncated = await sound('one');
      await truncated.writeAsBytes([1]);
      await novel();
      final snapshot = await library.load();
      expect(snapshot.entries.map((e) => e.item.id), ['same']);
      expect(await audio.chapter('a', toneId: 'one'), isNull);
    },
  );

  test(
    'a catalogue with a deleted body box cannot advertise readable chapters',
    () async {
      await novel();
      await Hive.close();
      await Hive.deleteBoxFromDisk('chapter_cache_v1');
      expect((await library.load()).entries, isEmpty);
      expect((await novels.stats()).chapterCount, 0);
      expect(await novels.cachedChapterIds('same'), isEmpty);
      expect(await novels.savedCatalogue('same'), isNotNull);
    },
  );

  test(
    'lazy reconciliation reads persisted bodies and repairs a same-count wrong index',
    () async {
      await novel();
      final catalog = Hive.box<dynamic>('chapter_cache_catalog_v1');
      final raw = Map<String, dynamic>.from(catalog.get('book:same'));
      raw['cachedChapterIds'] = ['wrong'];
      raw['cachedByteCount'] = 1000;
      await catalog.put('book:same', raw);
      await Hive.close();
      final snapshot = await library.load();
      expect(snapshot.entries.single.cachedIds, {'n'});
      expect(snapshot.bytes, 6);
      expect(Hive.isBoxOpen('chapter_cache_v1'), isFalse);
    },
  );

  test(
    'deletion updates item counts and byte totals without removing another tone',
    () async {
      await novel();
      final one = await sound('one');
      final two = await sound('two');
      var snapshot = await library.load();
      await library.remove(
        snapshot.entries.firstWhere((e) => e.toneId == 'one'),
      );
      snapshot = await library.load();
      expect(snapshot.entries, hasLength(2));
      expect(snapshot.bytes, 6 + 32);
      expect(await one.exists(), isFalse);
      expect(await two.exists(), isTrue);
      for (final entry in snapshot.entries) {
        await library.remove(entry);
      }
      snapshot = await library.load();
      expect(snapshot.entries, isEmpty);
      expect(snapshot.bytes, 0);
    },
  );

  test(
    'one unavailable store preserves other sources and reports partial data',
    () async {
      await sound('one');
      final partial = CachedLibrary(novels: _UnavailableNovels(), audio: audio);
      final snapshot = await partial.load();
      expect(snapshot.entries.map((entry) => entry.item.kind), ['audio']);
      expect(snapshot.bytes, 32);
      expect(snapshot.failedKinds, {'小说'});
    },
  );
}

class _UnavailableNovels extends ChapterCacheStore {
  @override
  Future<List<CachedBookSummary>> verifiedBooks() =>
      Future.error(StateError('Unavailable key'));
}
