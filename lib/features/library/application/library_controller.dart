import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:owvra/core/errors/app_exception.dart';
import 'package:owvra/core/providers.dart';
import 'package:owvra/features/library/data/catalog_repository.dart';
import 'package:owvra/features/library/domain/content.dart';

final catalogRepositoryProvider =
    Provider<CatalogRepository>((ref) => CatalogRepository(
          dio: ref.watch(dioProvider),
          paths: ref.watch(storagePathsProvider),
        ));

@immutable
class LibraryState {
  const LibraryState({
    this.contents = const <Content>[],
    this.isLoading = true,
    this.error,
  });

  final List<Content> contents;
  final bool isLoading;
  final AppException? error;

  LibraryState copyWith({
    List<Content>? contents,
    bool? isLoading,
    AppException? error,
    bool clearError = false,
  }) =>
      LibraryState(
        contents: contents ?? this.contents,
        isLoading: isLoading ?? this.isLoading,
        error: clearError ? null : (error ?? this.error),
      );
}

final libraryControllerProvider =
    NotifierProvider<LibraryController, LibraryState>(LibraryController.new);

class LibraryController extends Notifier<LibraryState> {
  CatalogRepository get _repo => ref.read(catalogRepositoryProvider);

  @override
  LibraryState build() {
    Future.microtask(_bootstrap);
    return const LibraryState();
  }

  Future<void> _bootstrap() async {
    final cached = await _repo.readCache();
    if (cached != null) {
      state = state.copyWith(contents: cached, isLoading: false);
    }
    await _revalidate();
  }

  Future<AppException?> _revalidate() async {
    try {
      final result = await _repo.fetchRemote();
      state = result.changed || state.isLoading
          ? state.copyWith(
              contents: result.contents, isLoading: false, clearError: true)
          : state.copyWith(isLoading: false, clearError: true);
      return null;
    } on AppException catch (e) {
      state = state.contents.isEmpty
          ? state.copyWith(isLoading: false, error: e)
          : state.copyWith(isLoading: false);
      return e;
    }
  }

  Future<AppException?> refresh() => _revalidate();

  Future<void> retry() async {
    state = state.copyWith(isLoading: true, clearError: true);
    await _revalidate();
  }
}
