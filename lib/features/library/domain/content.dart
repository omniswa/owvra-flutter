import 'package:flutter/foundation.dart';
import 'package:owvra/core/config/app_config.dart';

abstract final class ContentJsonKeys {
  static const String id = 'id';
  static const String date = 'date';
  static const String name = 'name';
  static const String title = 'title';
  static const String image = 'image';
  static const String file = 'file';
}

@immutable
class Content {
  const Content({
    required this.id,
    required this.date,
    required this.name,
    required this.title,
    required this.image,
    required this.file,
  });

  factory Content.fromJson(Map<String, dynamic> json) => Content(
        id: (json[ContentJsonKeys.id] as num).toInt(),
        date: json[ContentJsonKeys.date] as String,
        name: json[ContentJsonKeys.name] as String,
        title: json[ContentJsonKeys.title] as String,
        image: json[ContentJsonKeys.image] as String,
        file: json[ContentJsonKeys.file] as String,
      );

  final int id;
  final String date;
  final String name;
  final String title;
  final String image;
  final String file;

  String get imageUrl => AppConfig.assetBase.resolve(image).toString();
  Uri get fileUri => AppConfig.assetBase.resolve(file);

  @override
  bool operator ==(Object other) =>
      other is Content &&
      other.id == id &&
      other.date == date &&
      other.name == name &&
      other.title == title &&
      other.image == image &&
      other.file == file;

  @override
  int get hashCode => Object.hash(id, date, name, title, image, file);
}
