import 'package:owvra/core/errors/app_exception.dart';
import 'package:path/path.dart' as p;

abstract final class SafePath {
  static String join(String base, String segment) {
    final bad = segment.isEmpty ||
        segment == '.' ||
        segment == '..' ||
        segment.contains('/') ||
        segment.contains(r'\') ||
        segment.contains('\u0000');
    if (bad) throw UnsafePathException(segment);
    final joined = p.normalize(p.join(base, segment));
    if (!p.isWithin(base, joined)) throw UnsafePathException(segment);
    return joined;
  }
}
