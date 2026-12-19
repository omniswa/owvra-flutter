abstract final class CssReferenceRewriter {
  static final RegExp _url =
      RegExp(r'''url\(\s*(['"]?)([^'")]+?)\1\s*\)''', caseSensitive: false);
  static final RegExp _import =
      RegExp(r'''@import\s+(['"])([^'"]+)\1''', caseSensitive: false);

  static Set<String> collect(String css) => <String>{
        for (final m in _url.allMatches(css)) m.group(2)!.trim(),
        for (final m in _import.allMatches(css)) m.group(2)!.trim(),
      };

  static String rewrite(String css, Map<String, String> rawToLocal) {
    var out = css.replaceAllMapped(_url, (m) {
      final local = rawToLocal[m.group(2)!.trim()];
      return local == null ? m.group(0)! : 'url("$local")';
    });
    out = out.replaceAllMapped(_import, (m) {
      final local = rawToLocal[m.group(2)!.trim()];
      return local == null ? m.group(0)! : '@import "$local"';
    });
    return out;
  }
}
