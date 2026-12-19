import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:owvra/core/config/app_config.dart';
import 'package:owvra/core/storage/storage_paths.dart';
import 'package:owvra/features/download/data/content_storage.dart';

final storagePathsProvider =
    Provider<StoragePaths>((ref) => throw UnimplementedError());
final contentStorageProvider =
    Provider<ContentStorage>((ref) => throw UnimplementedError());
final initialDownloadedIdsProvider = Provider<Set<int>>((ref) => const <int>{});

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(BaseOptions(
    connectTimeout: AppConfig.connectTimeout,
    receiveTimeout: AppConfig.receiveTimeout,
    followRedirects: true,
  ));
  ref.onDispose(dio.close);
  return dio;
});
