import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:owvra/core/errors/app_exception.dart';
import 'package:owvra/core/providers.dart';
import 'package:owvra/features/download/services/content_downloader.dart';

final contentDownloaderProvider =
    Provider<ContentDownloader>((ref) => ContentDownloader(
          dio: ref.watch(dioProvider),
          storage: ref.watch(contentStorageProvider),
        ));

final downloadedContentsProvider =
    NotifierProvider<DownloadedContentsNotifier, Set<int>>(
        DownloadedContentsNotifier.new);

class DownloadedContentsNotifier extends Notifier<Set<int>> {
  @override
  Set<int> build() => ref.read(initialDownloadedIdsProvider);

  void markDownloaded(int id) => state = {...state, id};

  Future<void> delete(int id) async {
    try {
      await ref.read(contentStorageProvider).deleteContent(id);
    } on AppException {
      rethrow;
    } catch (e) {
      throw StorageException(e);
    }
    state = {...state}..remove(id);
  }
}
