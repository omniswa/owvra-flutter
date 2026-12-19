import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:owvra/core/config/app_config.dart';
import 'package:owvra/core/constants/app_strings.dart';
import 'package:owvra/core/errors/app_exception.dart';
import 'package:owvra/core/providers.dart';
import 'package:owvra/core/widgets/confirm_dialog.dart';
import 'package:owvra/features/download/application/download_providers.dart';
import 'package:owvra/features/download/presentation/download_sheet.dart';
import 'package:owvra/features/library/domain/content.dart';
import 'package:webview_flutter/webview_flutter.dart';

enum _ViewerAction { fullScreen, refresh, delete }

class ViewerScreen extends ConsumerStatefulWidget {
  const ViewerScreen({super.key, required this.content});

  final Content content;

  static Route<void> route(Content content) =>
      MaterialPageRoute<void>(builder: (_) => ViewerScreen(content: content));

  @override
  ConsumerState<ViewerScreen> createState() => _ViewerScreenState();
}

class _ViewerScreenState extends ConsumerState<ViewerScreen> {
  static const String _tapScript = '''
(function () {
  if (window.__viewerTapInstalled) return;
  window.__viewerTapInstalled = true;
  document.addEventListener('click', function (e) {
    var t = e.target;
    if (t && t.closest && t.closest('a,button,input,textarea,select,summary,[role="button"]')) return;
    ${AppConfig.viewerChannel}.postMessage('toggle');
  }, true);
})();
''';

  late final WebViewController _web;
  bool _immersive = false;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setVerticalScrollBarEnabled(false)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(AppConfig.viewerChannel,
          onMessageReceived: (_) => _setImmersive(!_immersive))
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) => _web.runJavaScript(_tapScript),
        onNavigationRequest: (r) => r.url.startsWith('file://')
            ? NavigationDecision.navigate
            : NavigationDecision.prevent,
      ));
    _load();
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Future<void> _load() {
    final file = ref.read(contentStorageProvider).indexFile(widget.content.id);
    return _web.loadFile(file.path);
  }

  void _setImmersive(bool value) {
    if (!mounted || value == _immersive) return;
    setState(() => _immersive = value);
    SystemChrome.setEnabledSystemUIMode(
        value ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
  }

  Future<void> _refresh() async {
    final ok = await showDownloadSheet(context, widget.content, refresh: true);
    if (ok == true && mounted) await _load();
  }

  Future<void> _delete() async {
    final ok = await confirmAction(
      context,
      title: AppStrings.deleteContentTitle,
      message: AppStrings.deleteContentMessage,
      confirmLabel: AppStrings.delete,
    );
    if (!ok || !mounted) return;
    try {
      await ref
          .read(downloadedContentsProvider.notifier)
          .delete(widget.content.id);
      if (mounted) Navigator.of(context).pop();
    } on AppException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  void _onAction(_ViewerAction action) {
    switch (action) {
      case _ViewerAction.fullScreen:
        _setImmersive(!_immersive);
      case _ViewerAction.refresh:
        _refresh();
      case _ViewerAction.delete:
        _delete();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _immersive
          ? null
          : AppBar(
              title: Text(widget.content.title,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              actions: [
                PopupMenuButton<_ViewerAction>(
                  onSelected: _onAction,
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                        value: _ViewerAction.fullScreen,
                        child: Text(AppStrings.fullScreen)),
                    PopupMenuItem(
                        value: _ViewerAction.refresh,
                        child: Text(AppStrings.refreshContent)),
                    PopupMenuItem(
                        value: _ViewerAction.delete,
                        child: Text(AppStrings.deleteContent)),
                  ],
                ),
              ],
            ),
      body: SafeArea(top: false, child: WebViewWidget(controller: _web)),
    );
  }
}
