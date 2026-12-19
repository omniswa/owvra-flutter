import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:owvra/core/config/app_config.dart';
import 'package:owvra/core/errors/app_exception.dart';
import 'package:owvra/core/storage/atomic_write.dart';
import 'package:owvra/core/storage/storage_paths.dart';
import 'package:owvra/features/library/domain/content.dart';

class CatalogRefresh {
  const CatalogRefresh(this.contents, {required this.changed});
  final List<Content> contents;
  final bool changed;
}

class CatalogRepository {
  CatalogRepository({required Dio dio, required StoragePaths paths})
      : _dio = dio,
        _file = paths.catalogFile;

  final Dio _dio;
  final File _file;

  /// Cached catalog for instant first paint; null if missing or corrupt.
  Future<List<Content>?> readCache() async {
    try {
      final raw = await _readRaw();
      return raw == null ? null : parse(raw);
    } on AppException {
      return null;
    }
  }

  /// Fetches the remote catalog; persists it only when the payload changed.
  Future<CatalogRefresh> fetchRemote() async {
    final String raw;
    try {
      final response = await _dio.get<String>(
        AppConfig.catalogUrl,
        options: Options(responseType: ResponseType.plain),
      );
      raw = response.data ?? '';
    } on DioException catch (e) {
      throw AppException.fromDio(e);
    }
    final contents = parse(raw); // validate before persisting
    final cached = await _readRaw();
    final changed = cached != raw;
    if (changed) {
      try {
        await writeStringAtomic(_file, raw);
      } on FileSystemException {
        // Non-fatal: UI still gets fresh data, cache just isn't updated.
      }
    }
    return CatalogRefresh(contents, changed: changed);
  }

  Future<String?> _readRaw() async {
    try {
      return await _file.exists() ? await _file.readAsString() : null;
    } on FileSystemException {
      return null;
    }
  }

  static List<Content> parse(String raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException catch (e) {
      throw CatalogParseException(e);
    }
    if (decoded is! List) throw const CatalogParseException();
    final contents = <Content>[];
    for (final item in decoded) {
      if (item is! Map<String, dynamic>) continue;
      try {
        contents.add(Content.fromJson(item));
      } on TypeError {
        continue; // skip malformed entries instead of failing the catalog
      }
    }
    contents.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : b.id.compareTo(a.id);
    });
    return contents;
  }
}
