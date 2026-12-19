import 'dart:convert';

import 'package:crypto/crypto.dart';

abstract final class AssetKey {
  static final RegExp _valid = RegExp(r'^[a-f0-9]{64}(\.[a-z0-9]{1,8})?$');
  static final RegExp _ext = RegExp(r'^[a-z0-9]{1,8}$');

  static bool isValid(String key) => _valid.hasMatch(key);

  static String fromUrl(Uri url) {
    final canonical = url.removeFragment().toString();
    final digest = sha256.convert(utf8.encode(canonical)).toString();
    final last = url.pathSegments.isEmpty ? '' : url.pathSegments.last;
    final dot = last.lastIndexOf('.');
    final ext = dot < 0 ? '' : last.substring(dot + 1).toLowerCase();
    return _ext.hasMatch(ext) ? '$digest.$ext' : digest;
  }
}
