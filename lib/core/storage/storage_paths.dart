import 'dart:io';

import 'package:owvra/core/constants/storage_names.dart';
import 'package:owvra/core/storage/safe_path.dart';
import 'package:owvra/features/download/domain/asset_key.dart';
import 'package:owvra/core/errors/app_exception.dart';
import 'package:path/path.dart' as p;

class StoragePaths {
  StoragePaths(this.root);

  final Directory root;

  Directory get contentsDir =>
      Directory(p.join(root.path, StorageNames.contents));
  Directory get sharedDir =>
      Directory(p.join(root.path, StorageNames.sharedAssets));
  Directory get stagingDir =>
      Directory(p.join(root.path, StorageNames.staging));
  File get catalogFile => File(p.join(root.path, StorageNames.catalogCache));
  File get refIndexFile => File(p.join(root.path, StorageNames.refIndex));

  Directory contentDir(int id) =>
      Directory(SafePath.join(contentsDir.path, '$id'));
  File contentIndexFile(int id) =>
      File(p.join(contentDir(id).path, StorageNames.indexHtml));
  File contentManifestFile(int id) =>
      File(p.join(contentDir(id).path, StorageNames.manifest));
  Directory backupDir(int id) => Directory(
      SafePath.join(stagingDir.path, '$id${StorageNames.backupSuffix}'));

  File sharedAsset(String key) {
    if (!AssetKey.isValid(key)) throw UnsafePathException(key);
    return File(SafePath.join(sharedDir.path, key));
  }
}
