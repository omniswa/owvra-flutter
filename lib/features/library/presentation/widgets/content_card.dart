import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:owvra/core/config/app_config.dart';
import 'package:owvra/core/constants/app_strings.dart';
import 'package:owvra/core/utils/formatters.dart';
import 'package:owvra/features/download/application/download_providers.dart';
import 'package:owvra/features/library/domain/content.dart';

enum _CardAction { delete }

class ContentCard extends ConsumerWidget {
  const ContentCard(
      {super.key,
      required this.content,
      required this.onTap,
      required this.onDelete});

  final Content content;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  static const _scrim = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: [0.45, 1],
      colors: [Color(0x00000000), Color(0xD9000000)],
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final downloaded = ref.watch(
        downloadedContentsProvider.select((s) => s.contains(content.id)));

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      child: InkWell(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CachedNetworkImage(
              imageUrl: content.imageUrl,
              fit: BoxFit.cover,
              memCacheWidth: AppConfig.coverCacheWidthPx,
              fadeInDuration: const Duration(milliseconds: 150),
              placeholder: (_, __) =>
                  ColoredBox(color: scheme.surfaceContainerHighest),
              errorWidget: (_, __, ___) => ColoredBox(
                color: scheme.surfaceContainerHighest,
                child: Icon(Icons.menu_book_outlined,
                    color: scheme.outline, size: 40),
              ),
            ),
            const Positioned.fill(child: DecoratedBox(decoration: _scrim)),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(content.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(
                          color: Colors.white, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(content.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: Colors.white70)),
                  Text(Formatters.date(content.date),
                      style: text.labelSmall?.copyWith(color: Colors.white60)),
                ],
              ),
            ),
            if (downloaded)
              Positioned(
                top: 6,
                right: 6,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                      color: scheme.primaryContainer, shape: BoxShape.circle),
                  child: SizedBox.square(
                    dimension: 32,
                    child: PopupMenuButton<_CardAction>(
                      tooltip: AppStrings.downloaded,
                      padding: EdgeInsets.zero,
                      iconSize: 18,
                      icon: Icon(Icons.download_done_rounded,
                          color: scheme.onPrimaryContainer),
                      onSelected: (_) => onDelete(),
                      itemBuilder: (_) => const [
                        PopupMenuItem<_CardAction>(
                          value: _CardAction.delete,
                          child: ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.delete_outline_rounded),
                            title: Text(AppStrings.deleteDownload),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
