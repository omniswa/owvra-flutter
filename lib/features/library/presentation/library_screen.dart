import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:owvra/core/constants/app_strings.dart';
import 'package:owvra/core/config/app_config.dart';
import 'package:owvra/core/errors/app_exception.dart';
import 'package:owvra/core/widgets/confirm_dialog.dart';
import 'package:owvra/core/widgets/error_view.dart';
import 'package:owvra/features/download/application/download_providers.dart';
import 'package:owvra/features/download/presentation/download_sheet.dart';
import 'package:owvra/features/library/application/library_controller.dart';
import 'package:owvra/features/library/domain/content.dart';
import 'package:owvra/features/library/presentation/widgets/content_card.dart';
import 'package:owvra/features/viewer/presentation/viewer_screen.dart';

enum _LibrarySort { newest, oldest, title, author }

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  String _query = '';
  _LibrarySort _sort = _LibrarySort.newest;
  bool _isSearchOpen = false;

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(libraryControllerProvider);
    final controller = ref.read(libraryControllerProvider.notifier);

    final contents = _sortContents(state.contents);
    return Scaffold(
      appBar: _buildAppBar(context),
      body: RefreshIndicator(
        onRefresh: () async {
          final error = await controller.refresh();
          if (error != null && context.mounted) {
            showMessage(context, AppStrings.refreshFailed);
          }
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (state.contents.isEmpty && state.isLoading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (state.contents.isEmpty && state.error != null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorView(
                  title: AppStrings.loadFailedTitle,
                  message: state.error!.message,
                  onRetry: controller.retry,
                ),
              )
            else if (state.contents.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text(AppStrings.emptyLibrary)),
              )
            else if (contents.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          size: 40,
                          color: Theme.of(context).colorScheme.outline,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          AppStrings.noSearchResults,
                          style: Theme.of(context).textTheme.titleMedium,
                          textAlign: TextAlign.center,
                        ),
                        TextButton(
                          onPressed: _clearSearch,
                          child: const Text(AppStrings.clearSearch),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                    16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: AppConfig.gridMaxCrossAxisExtent,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: AppConfig.gridAspectRatio,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) {
                      final content = contents[i];
                      return ContentCard(
                        key: ValueKey<int>(content.id),
                        content: content,
                        onTap: () => _open(context, ref, content),
                        onDelete: () => _delete(context, ref, content),
                      );
                    },
                    childCount: contents.length,
                    findChildIndexCallback: (key) {
                      if (key is! ValueKey<int>) return null;
                      final i = contents.indexWhere((b) => b.id == key.value);
                      return i < 0 ? null : i;
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    Theme.of(context).colorScheme;
    return AppBar(
      title: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: _isSearchOpen
            ? TextField(
                key: const ValueKey('library-search'),
                controller: _searchController,
                focusNode: _searchFocusNode,
                onChanged: (value) => setState(() => _query = value),
                textInputAction: TextInputAction.search,
                style: Theme.of(context).textTheme.titleMedium,
                decoration: InputDecoration(
                  hintText: AppStrings.searchLibraryHint,
                  prefixIcon: const Icon(Icons.search_rounded),
                  prefixIconConstraints:
                      const BoxConstraints(minWidth: 36, maxWidth: 40),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: AppStrings.clearSearch,
                          onPressed: _clearSearch,
                          icon: const Icon(Icons.close_rounded),
                        ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              )
            : const Text(
                AppStrings.libraryTitle,
                key: ValueKey('library-title'),
              ),
      ),
      actions: [
        IconButton(
          tooltip:
              _isSearchOpen ? AppStrings.close : AppStrings.searchLibraryHint,
          onPressed: _isSearchOpen ? _closeSearch : _openSearch,
          icon: Icon(
            _isSearchOpen ? Icons.close_rounded : Icons.search_rounded,
          ),
        ),
        PopupMenuButton<_LibrarySort>(
          menuPadding: EdgeInsets.zero,
          tooltip: AppStrings.sortLibraryTooltip,
          initialValue: _sort,
          onSelected: (sort) => setState(() => _sort = sort),
          itemBuilder: (context) => [
            _sortMenuItem(_LibrarySort.newest, AppStrings.sortNewest),
            _sortMenuItem(_LibrarySort.oldest, AppStrings.sortOldest),
            _sortMenuItem(_LibrarySort.title, AppStrings.sortTitle),
            _sortMenuItem(_LibrarySort.author, AppStrings.sortAuthor),
          ],
          icon: const Icon(Icons.sort_outlined),
        ),
      ],
    );
  }

  PopupMenuItem<_LibrarySort> _sortMenuItem(
    _LibrarySort sort,
    String label,
  ) =>
      PopupMenuItem<_LibrarySort>(
        value: sort,
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: _sort == sort ? const Icon(Icons.check_rounded) : null,
            ),
            SizedBox(width: 10),
            Text(label),
          ],
        ),
      );

  List<Content> _sortContents(List<Content> contents) {
    final query = _query.trim().toLowerCase();
    final filtered = contents
        .where((content) =>
            query.isEmpty ||
            content.title.toLowerCase().contains(query) ||
            content.name.toLowerCase().contains(query))
        .toList();

    filtered.sort((a, b) {
      switch (_sort) {
        case _LibrarySort.newest:
          return _compareDate(b, a);
        case _LibrarySort.oldest:
          return _compareDate(a, b);
        case _LibrarySort.title:
          return _compareText(a.title, b.title, a.id, b.id);
        case _LibrarySort.author:
          return _compareText(a.name, b.name, a.id, b.id);
      }
    });
    return filtered;
  }

  int _compareDate(Content a, Content b) {
    final byDate = a.date.compareTo(b.date);
    return byDate != 0 ? byDate : a.id.compareTo(b.id);
  }

  int _compareText(String a, String b, int aId, int bId) {
    final byText = a.toLowerCase().compareTo(b.toLowerCase());
    return byText != 0 ? byText : aId.compareTo(bId);
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  void _openSearch() {
    setState(() => _isSearchOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocusNode.requestFocus();
    });
  }

  void _closeSearch() {
    _searchFocusNode.unfocus();
    _searchController.clear();
    setState(() {
      _isSearchOpen = false;
      _query = '';
    });
  }

  Future<void> _open(
      BuildContext context, WidgetRef ref, Content content) async {
    final downloaded =
        ref.read(downloadedContentsProvider).contains(content.id);
    if (!downloaded) {
      final ok = await showDownloadSheet(context, content);
      if (ok != true || !context.mounted) return;
    }
    await Navigator.of(context).push(ViewerScreen.route(content));
  }

  Future<void> _delete(
      BuildContext context, WidgetRef ref, Content content) async {
    final ok = await confirmAction(
      context,
      title: AppStrings.deleteContentTitle,
      message: AppStrings.deleteContentMessage,
      confirmLabel: AppStrings.delete,
    );
    if (!ok) return;
    try {
      await ref.read(downloadedContentsProvider.notifier).delete(content.id);
    } on AppException catch (e) {
      if (context.mounted) showMessage(context, e.message);
    }
  }
}
