import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:owvra/app.dart';
import 'package:owvra/core/providers.dart';
import 'package:owvra/core/storage/storage_paths.dart';
import 'package:owvra/features/download/data/content_storage.dart';
import 'package:path_provider/path_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final root = await getApplicationSupportDirectory();
  final paths = StoragePaths(root);
  final storage = ContentStorage(paths);
  await storage.prepare();
  final downloaded = await storage.downloadedIds();

  runApp(ProviderScope(
    overrides: [
      storagePathsProvider.overrideWithValue(paths),
      contentStorageProvider.overrideWithValue(storage),
      initialDownloadedIdsProvider.overrideWithValue(downloaded),
    ],
    child: const MainApp(),
  ));
}
