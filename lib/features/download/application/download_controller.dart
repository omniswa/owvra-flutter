import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:owvra/core/errors/app_exception.dart';
import 'package:owvra/features/download/application/download_providers.dart';
import 'package:owvra/features/download/domain/download_progress.dart';
import 'package:owvra/features/library/domain/content.dart';

@immutable
class DownloadRequest {
  const DownloadRequest(this.content, {this.refresh = false});
  final Content content;
  final bool refresh;

  @override
  bool operator ==(Object other) =>
      other is DownloadRequest &&
      other.content.id == content.id &&
      other.refresh == refresh;

  @override
  int get hashCode => Object.hash(content.id, refresh);
}

enum DownloadStatus { running, completed, failed, cancelled }

@immutable
class DownloadState {
  const DownloadState({
    this.status = DownloadStatus.running,
    this.progress = DownloadProgress.zero,
    this.fraction,
    this.isCancelling = false,
    this.error,
  });

  final DownloadStatus status;
  final DownloadProgress progress;
  final double? fraction;
  final bool isCancelling;
  final AppException? error;

  DownloadState copyWith({
    DownloadStatus? status,
    DownloadProgress? progress,
    double? fraction,
    bool? isCancelling,
    AppException? error,
  }) =>
      DownloadState(
        status: status ?? this.status,
        progress: progress ?? this.progress,
        fraction: fraction ?? this.fraction,
        isCancelling: isCancelling ?? this.isCancelling,
        error: error ?? this.error,
      );
}

final downloadControllerProvider = NotifierProvider.autoDispose
    .family<DownloadController, DownloadState, DownloadRequest>(
        DownloadController.new);

class DownloadController
    extends AutoDisposeFamilyNotifier<DownloadState, DownloadRequest> {
  CancelToken? _token;
  bool _disposed = false;

  @override
  DownloadState build(DownloadRequest arg) {
    ref.onDispose(() {
      _disposed = true;
      _token?.cancel('disposed');
    });
    Future.microtask(_start);
    return const DownloadState();
  }

  Future<void> _start() async {
    if (_disposed) return;
    final token = CancelToken();
    _token = token;
    state = const DownloadState();
    try {
      await ref.read(contentDownloaderProvider).download(
            arg.content,
            cancelToken: token,
            forceRefresh: arg.refresh,
            onProgress: _onProgress,
          );
      if (_disposed) return;
      ref
          .read(downloadedContentsProvider.notifier)
          .markDownloaded(arg.content.id);
      state = state.copyWith(status: DownloadStatus.completed);
    } on DownloadCancelledException {
      if (!_disposed) state = state.copyWith(status: DownloadStatus.cancelled);
    } on AppException catch (e) {
      if (!_disposed) {
        state = state.copyWith(status: DownloadStatus.failed, error: e);
      }
    } catch (e) {
      if (!_disposed) {
        state = state.copyWith(
            status: DownloadStatus.failed, error: UnexpectedException(e));
      }
    }
  }

  void _onProgress(DownloadProgress p) {
    if (_disposed) return;
    final f = p.fraction;
    final prev = state.fraction;
    state = state.copyWith(
      progress: p,
      fraction: f == null ? null : (prev != null && prev > f ? prev : f),
    );
  }

  void cancel() {
    if (state.status != DownloadStatus.running) return;
    state = state.copyWith(isCancelling: true);
    _token?.cancel('user');
  }

  Future<void> retry() => _start();
}
