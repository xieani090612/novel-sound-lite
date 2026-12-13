import 'dart:io';

/// 只删属于给定根目录的文件。
///
/// 记录里的路径可以被改箱内容的人指向任意位置，直接 `File(...).delete()`
/// 就成了任意文件删除（听书侧 `_deleteOwnedFile` 同源）。路径不在
/// `offline` 根内时保留文件、只删记录。两边都解析成真实路径再比：
/// `absolute` 不折叠 `..`，`<root>/../x` 会被误判为根内。
Future<void> deleteOwnedDownloadFile(Directory rootDir, String filePath) async {
  try {
    final root = await rootDir.resolveSymbolicLinks();
    final file = File(filePath);
    if (await FileSystemEntity.type(filePath, followLinks: false) ==
        FileSystemEntityType.notFound) {
      return;
    }
    final resolved = await file.resolveSymbolicLinks();
    final normalizedRoot = root.replaceAll('\\', '/').toLowerCase();
    final normalized = resolved.replaceAll('\\', '/').toLowerCase();
    if (normalized != normalizedRoot &&
        !normalized.startsWith('$normalizedRoot/')) {
      return;
    }
    await file.delete();
    if (await file.exists()) {
      throw FileSystemException('Download file deletion incomplete', filePath);
    }
  } on ArgumentError catch (_) {
    // Invalid persisted paths do not authorize a file deletion.
  }
}
