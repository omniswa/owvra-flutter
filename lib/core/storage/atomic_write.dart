import 'dart:io';

import 'package:owvra/core/constants/storage_names.dart';

Future<void> writeStringAtomic(File target, String content) async {
  await target.parent.create(recursive: true);
  final tmp = File('${target.path}${StorageNames.tempSuffix}');
  await tmp.writeAsString(content, flush: true);
  await tmp.rename(target.path);
}
