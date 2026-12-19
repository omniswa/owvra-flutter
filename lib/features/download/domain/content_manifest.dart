import 'dart:convert';

import 'package:owvra/features/download/domain/asset_key.dart';

class ContentManifest {
  const ContentManifest({
    required this.contentId,
    required this.sourceUrl,
    required this.downloadedAt,
    required this.assets,
  });

  factory ContentManifest.fromJson(Map<String, dynamic> json) =>
      ContentManifest(
        contentId: (json['contentId'] as num).toInt(),
        sourceUrl: json['sourceUrl'] as String,
        downloadedAt: DateTime.parse(json['downloadedAt'] as String),
        assets: (json['assets'] as Map<String, dynamic>)
            .map((k, v) => MapEntry(k, v as String)),
      );

  final int contentId;
  final String sourceUrl;
  final DateTime downloadedAt;
  final Map<String, String> assets;

  Set<String> get assetKeys => assets.keys.where(AssetKey.isValid).toSet();

  String encode() => jsonEncode({
        'contentId': contentId,
        'sourceUrl': sourceUrl,
        'downloadedAt': downloadedAt.toUtc().toIso8601String(),
        'assets': assets,
      });
}
