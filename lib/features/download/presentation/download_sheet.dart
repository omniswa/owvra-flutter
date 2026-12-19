import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:owvra/core/constants/app_strings.dart';
import 'package:owvra/core/utils/formatters.dart';
import 'package:owvra/features/download/application/download_controller.dart';
import 'package:owvra/features/library/domain/content.dart';

Future<bool?> showDownloadSheet(BuildContext context, Content content,
    {bool refresh = false}) {
  return showModalBottomSheet<bool>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    useSafeArea: true,
    builder: (_) => PopScope(
      canPop: false,
      child: DownloadSheet(request: DownloadRequest(content, refresh: refresh)),
    ),
  );
}

class DownloadSheet extends ConsumerWidget {
  const DownloadSheet({super.key, required this.request});

  final DownloadRequest request;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = downloadControllerProvider(request);
    ref.listen<DownloadState>(provider, (_, next) {
      if (next.status == DownloadStatus.completed) {
        Navigator.of(context).pop(true);
      }
      if (next.status == DownloadStatus.cancelled) {
        Navigator.of(context).pop(false);
      }
    });

    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    final theme = Theme.of(context);
    final failed = state.status == DownloadStatus.failed;
    final fraction = state.fraction;
    final total = state.progress.total;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            failed
                ? AppStrings.downloadFailed
                : (request.refresh
                    ? AppStrings.updating
                    : AppStrings.downloading),
            style: theme.textTheme.labelLarge
                ?.copyWith(color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 4),
          Text(request.content.title,
              style: theme.textTheme.titleLarge,
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 20),
          if (failed) ...[
            Text(state.error?.message ?? AppStrings.errorUnexpected,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.error)),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text(AppStrings.close),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                      onPressed: controller.retry,
                      child: const Text(AppStrings.retry)),
                ),
              ],
            ),
          ] else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(value: fraction, minHeight: 8),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                    fraction == null
                        ? AppStrings.preparing
                        : '${(fraction * 100).floor()}%',
                    style: theme.textTheme.labelLarge),
                Text(
                  total == null
                      ? Formatters.bytes(state.progress.received)
                      : '${Formatters.bytes(state.progress.received)} / ${Formatters.bytes(total)}',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: state.isCancelling ? null : controller.cancel,
                child: Text(state.isCancelling
                    ? AppStrings.cancelling
                    : AppStrings.cancel),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
