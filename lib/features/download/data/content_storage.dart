import 'dart:convert';
import 'dart:io';

import 'package:owvra/core/constants/storage_names.dart';
import 'package:owvra/core/errors/app_exception.dart';
import 'package:owvra/core/storage/atomic_write.dart';
import 'package:owvra/core/storage/storage_paths.dart';
import 'package:owvra/core/utils/mutex.dart';
import 'package:owvra/features/download/domain/content_manifest.dart';
import 'package:path/path.dart' as p;

class ContentStorage {
  ContentStorage(this._paths);

  final StoragePaths _paths;
  final Mutex _lock = Mutex();
  final Map<String, Set<int>> _refs = <String, Set<int>>{};
  final Map<int, Set<String>> _pins = <int, Set<String>>{};

  // ---- lifecycle --------------------------------------------------------

  Future<void> prepare() => _lock.protect(() async {
        await _paths.contentsDir.create(recursive: true);
        await _paths.sharedDir.create(recursive: true);
        if (await _paths.stagingDir.exists()) {
          await _paths.stagingDir.delete(recursive: true);
        }
        await _paths.stagingDir.create(recursive: true);
        await _rebuildRefs();
        await _persistRefs();
        await _sweepUnreferenced();
      });

  // ---- queries ----------------------------------------------------------

  File indexFile(int id) => _paths.contentIndexFile(id);

  Future<Set<int>> downloadedIds() async {
    final ids = <int>{};
    if (!await _paths.contentsDir.exists()) return ids;
    await for (final e in _paths.contentsDir.list(followLinks: false)) {
      final id = e is Directory ? int.tryParse(p.basename(e.path)) : null;
      if (id == null) continue;
      if (await _paths.contentIndexFile(id).exists() &&
          await _paths.contentManifestFile(id).exists()) {
        ids.add(id);
      }
    }
    return ids;
  }

  Future<bool> hasAsset(String key) => _paths.sharedAsset(key).exists();

  // ---- download-job helpers --------------------------------------------

  Future<Directory> createStagingDir(int contentId) async {
    final dir = Directory(p.join(
      _paths.stagingDir.path,
      '$contentId-${DateTime.now().microsecondsSinceEpoch}',
    ));
    await dir.create(recursive: true);
    return dir;
  }

  Future<void> deleteStaging(Directory dir) async {
    try {
      if (await dir.exists()) await dir.delete(recursive: true);
    } on FileSystemException {
      // best effort; staging is wiped on next launch
    }
  }

  void pin(int jobId, String key) =>
      _pins.putIfAbsent(jobId, () => <String>{}).add(key);
  void endJob(int jobId) => _pins.remove(jobId);

  Future<void> installAsset(String key, File temp) async {
    await temp.rename(_paths.sharedAsset(key).path);
  }

  // ---- commit / delete --------------------------------------------------

  Future<void> commitContent(
          int id, Directory stage, ContentManifest manifest) =>
      _lock.protect(() async {
        try {
          await File(p.join(stage.path, StorageNames.manifest))
              .writeAsString(manifest.encode(), flush: true);
          final target = _paths.contentDir(id);
          final backup = _paths.backupDir(id);
          if (await backup.exists()) await backup.delete(recursive: true);
          final hadOld = await target.exists();
          if (hadOld) await target.rename(backup.path);
          try {
            await stage.rename(target.path);
          } on FileSystemException {
            if (hadOld) await backup.rename(target.path);
            rethrow;
          }
          if (hadOld) await deleteStaging(backup);

          _pins.remove(id);
          final orphans = _applyRefs(id, manifest.assetKeys);
          await _persistRefs();
          await _deleteAssets(orphans);
        } on FileSystemException catch (e) {
          throw StorageException(e);
        }
      });

  Future<void> deleteContent(int id) => _lock.protect(() async {
        try {
          final dir = _paths.contentDir(id);
          if (await dir.exists()) await dir.delete(recursive: true);
          final orphans = _applyRefs(id, const <String>{});
          await _persistRefs();
          await _deleteAssets(orphans);
        } on FileSystemException catch (e) {
          throw StorageException(e);
        }
      });

  // ---- reference index (callers must hold the lock) ---------------------

  List<String> _applyRefs(int id, Set<String> keys) {
    final orphaned = <String>[];
    _refs.removeWhere((key, ids) {
      if (!keys.contains(key)) ids.remove(id);
      if (ids.isEmpty) {
        orphaned.add(key);
        return true;
      }
      return false;
    });
    for (final key in keys) {
      _refs.putIfAbsent(key, () => <int>{}).add(id);
    }
    return orphaned.where((k) => !_isPinned(k)).toList();
  }

  bool _isPinned(String key) => _pins.values.any((s) => s.contains(key));

  Future<void> _deleteAssets(List<String> keys) async {
    for (final key in keys) {
      try {
        final f = _paths.sharedAsset(key);
        if (await f.exists()) await f.delete();
      } on FileSystemException {
        // swept on next launch
      }
    }
  }

  Future<void> _rebuildRefs() async {
    _refs.clear();
    await for (final e in _paths.contentsDir.list(followLinks: false)) {
      final id = e is Directory ? int.tryParse(p.basename(e.path)) : null;
      if (id == null) continue;
      final manifest = await _readManifest(id);
      if (manifest == null) continue;
      for (final key in manifest.assetKeys) {
        _refs.putIfAbsent(key, () => <int>{}).add(id);
      }
    }
  }

  Future<ContentManifest?> _readManifest(int id) async {
    try {
      final f = _paths.contentManifestFile(id);
      if (!await f.exists()) return null;
      return ContentManifest.fromJson(
          jsonDecode(await f.readAsString()) as Map<String, dynamic>);
    } on Object {
      return null;
    }
  }

  Future<void> _persistRefs() => writeStringAtomic(
        _paths.refIndexFile,
        jsonEncode(_refs.map((k, v) => MapEntry(k, v.toList()..sort()))),
      );

  Future<void> _sweepUnreferenced() async {
    await for (final e in _paths.sharedDir.list(followLinks: false)) {
      if (e is File && !_refs.containsKey(p.basename(e.path))) {
        try {
          await e.delete();
        } on FileSystemException {
          // ignore
        }
      }
    }
  }
}
