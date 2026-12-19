import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:owvra/core/config/app_config.dart';
import 'package:owvra/core/constants/storage_names.dart';
import 'package:owvra/core/errors/app_exception.dart';
import 'package:owvra/features/download/data/content_storage.dart';
import 'package:owvra/features/download/domain/asset_key.dart';
import 'package:owvra/features/download/domain/content_manifest.dart';
import 'package:owvra/features/download/domain/download_progress.dart';
import 'package:owvra/features/download/services/css_reference_rewriter.dart';
import 'package:owvra/features/download/services/html_asset_document.dart';
import 'package:owvra/features/download/services/reference_resolver.dart';
import 'package:owvra/features/library/domain/content.dart';
import 'package:path/path.dart' as p;

class ContentDownloader {
  ContentDownloader(
      {required Dio dio,
      required ContentStorage storage,
      ReferenceResolver? resolver})
      : _dio = dio,
        _storage = storage,
        _resolver = resolver ?? ReferenceResolver.fromConfig();

  final Dio _dio;
  final ContentStorage _storage;
  final ReferenceResolver _resolver;

  Future<void> download(
    Content content, {
    required CancelToken cancelToken,
    required void Function(DownloadProgress progress) onProgress,
    bool forceRefresh = false,
  }) =>
      _DownloadJob(
        content: content,
        dio: _dio,
        storage: _storage,
        resolver: _resolver,
        cancelToken: cancelToken,
        onProgress: onProgress,
        force: forceRefresh,
      ).run();
}

class _DownloadJob {
  _DownloadJob({
    required this.content,
    required this.dio,
    required this.storage,
    required this.resolver,
    required this.cancelToken,
    required this.onProgress,
    required this.force,
  });

  final Content content;
  final Dio dio;
  final ContentStorage storage;
  final ReferenceResolver resolver;
  final CancelToken cancelToken;
  final void Function(DownloadProgress) onProgress;
  final bool force;

  static final Options _identity =
      Options(headers: {'Accept-Encoding': 'identity'});

  late final Directory _stage;
  bool _finished = false;
  int _tmpCounter = 0;

  final Map<String, Future<String?>> _binaryByUrl = {};
  final Map<String, String?> _results = {};
  final Map<String, String> _manifestAssets = {};

  final Map<String, int> _received = {};
  final Map<String, int> _totals = {};
  int _mainTotal = 0;
  final Stopwatch _clock = Stopwatch()..start();
  int _lastEmitMs = -1000;

  Future<void> run() async {
    _stage = await storage.createStagingDir(content.id);
    try {
      final pageUrl = resolver.resolve(content.file, AppConfig.assetBase) ??
          (throw UnsafePathException(content.file));
      final pageBytes = await _getBytes(pageUrl, isMain: true);
      final doc =
          HtmlAssetDocument.parse(utf8.decode(pageBytes, allowMalformed: true));

      final baseHref = doc.baseHref;
      final base = baseHref == null
          ? pageUrl
          : (resolver.resolve(baseHref, pageUrl) ?? pageUrl);

      final rawToUrl = <String, Uri>{};
      for (final raw in doc.rawUrls) {
        final url = resolver.resolve(raw, base);
        if (url != null) rawToUrl[raw] = url;
      }
      final unique = rawToUrl.values.map((u) => u.toString()).toSet().toList();
      if (unique.length > AppConfig.maxAssetsPerContent) {
        throw const TooManyAssetsException();
      }

      await _runPool(unique, (u) async {
        await _fetchAsset(Uri.parse(u), const <String>{});
      });

      final rawToLocal = <String, String>{};
      for (final e in rawToUrl.entries) {
        final key = _results[e.value.toString()];
        if (key != null) {
          rawToLocal[e.key] = '${StorageNames.sharedFromContent}/$key';
        }
      }
      doc.rewrite(rawToLocal);
      await File(p.join(_stage.path, StorageNames.indexHtml))
          .writeAsString(doc.toHtml(), flush: true);

      if (cancelToken.isCancelled) throw const DownloadCancelledException();
      await storage.commitContent(
        content.id,
        _stage,
        ContentManifest(
          contentId: content.id,
          sourceUrl: pageUrl.toString(),
          downloadedAt: DateTime.now(),
          assets: Map<String, String>.of(_manifestAssets),
        ),
      );
      _emit(force: true);
    } on DioException catch (e) {
      throw AppException.fromDio(e);
    } on FileSystemException catch (e) {
      throw StorageException(e);
    } finally {
      _finished = true;
      storage.endJob(content.id);
      await storage.deleteStaging(_stage);
    }
  }

  // ---- assets -----------------------------------------------------------

  Future<String?> _fetchAsset(Uri url, Set<String> ancestors) async {
    final id = url.toString();
    if (ancestors.contains(id)) return null;
    final key = AssetKey.fromUrl(url);
    if (!_finished) storage.pin(content.id, key);

    final isCss = url.path.toLowerCase().endsWith('.css');
    final result = isCss
        ? await _loadCss(url, key, ancestors)
        : await (_binaryByUrl[id] ??= _loadBinary(url, key));
    if (result != null) _manifestAssets[key] = id;
    _results[id] = result;
    return result;
  }

  Future<String?> _loadBinary(Uri url, String key) async {
    if (!force && await storage.hasAsset(key)) return key;
    final tmp = _tempFile();
    try {
      await dio.download(
        url.toString(),
        tmp.path,
        cancelToken: cancelToken,
        options: _identity,
        onReceiveProgress: (r, t) => _progress(url, r, t),
      );
    } on DioException catch (e) {
      if (_isMissing(e)) return null;
      rethrow;
    }
    await storage.installAsset(key, tmp);
    return key;
  }

  Future<String?> _loadCss(Uri url, String key, Set<String> ancestors) async {
    final List<int> bytes;
    try {
      bytes = await _getBytes(url);
    } on DioException catch (e) {
      if (_isMissing(e)) return null;
      rethrow;
    }
    final css = utf8.decode(bytes, allowMalformed: true);
    final chain = <String>{...ancestors, url.toString()};
    final rawToLocal = <String, String>{};

    if (chain.length <= AppConfig.maxCssNestingDepth) {
      final refs = <String, Uri>{};
      for (final raw in CssReferenceRewriter.collect(css)) {
        final u = resolver.resolve(raw, url);
        if (u != null) refs[raw] = u;
      }
      final results = <String, String?>{};
      await _runPool(refs.values.map((u) => u.toString()).toSet().toList(),
          (u) async {
        results[u] = await _fetchAsset(Uri.parse(u), chain);
      });
      for (final e in refs.entries) {
        final nested = results[e.value.toString()];
        if (nested != null) {
          rawToLocal[e.key] = nested;
        }
      }
    }

    final tmp = _tempFile();
    await tmp.writeAsString(CssReferenceRewriter.rewrite(css, rawToLocal),
        flush: true);
    await storage.installAsset(key, tmp);
    return key;
  }

  // ---- network helpers --------------------------------------------------

  Future<List<int>> _getBytes(Uri url, {bool isMain = false}) async {
    final response = await dio.get<List<int>>(
      url.toString(),
      cancelToken: cancelToken,
      options:
          Options(responseType: ResponseType.bytes, headers: _identity.headers),
      onReceiveProgress: (r, t) => _progress(url, r, t, isMain: isMain),
    );
    return response.data ?? const <int>[];
  }

  bool _isMissing(DioException e) {
    final code = e.response?.statusCode;
    return code == 404 || code == 410;
  }

  File _tempFile() => File(
      p.join(_stage.path, '${_tmpCounter++}${StorageNames.partExtension}'));

  Future<void> _runPool(
      List<String> items, Future<void> Function(String) job) async {
    if (items.isEmpty) return;
    final it = items.iterator;
    Future<void> worker() async {
      while (it.moveNext()) {
        await job(it.current);
      }
    }

    final n = math.min(AppConfig.maxConcurrentDownloads, items.length);
    try {
      await Future.wait(List.generate(n, (_) => worker()), eagerError: true);
    } catch (_) {
      if (!cancelToken.isCancelled) {
        cancelToken.cancel('sibling failure');
      }
      rethrow;
    }
  }

  // ---- progress ---------------------------------------------------------

  void _progress(Uri url, int received, int total, {bool isMain = false}) {
    final id = url.toString();
    _received[id] = received;
    if (total > 0) _totals[id] = total;
    if (isMain && total > 0) _mainTotal = total;
    _emit();
  }

  void _emit({bool force = false}) {
    final now = _clock.elapsedMilliseconds;
    if (!force &&
        now - _lastEmitMs < AppConfig.progressThrottle.inMilliseconds) {
      return;
    }
    _lastEmitMs = now;
    var received = 0;
    var total = 0;
    _received.forEach((url, r) {
      received += r;
      total += math.max(_totals[url] ?? 0, r);
    });
    onProgress(DownloadProgress(
        received: received, total: _mainTotal > 0 ? total : null));
  }
}
