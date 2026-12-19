import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

class _AttributeRef {
  const _AttributeRef(this.element, this.attribute, {required this.isSrcset});
  final dom.Element element;
  final String attribute;
  final bool isSrcset;
}

class _SrcsetCandidate {
  const _SrcsetCandidate(this.url, this.descriptor);
  final String url;
  final String descriptor;

  static List<_SrcsetCandidate> parse(String value) {
    final out = <_SrcsetCandidate>[];
    for (final part in value.split(',')) {
      final t = part.trim();
      if (t.isEmpty) continue;
      final i = t.indexOf(RegExp(r'\s'));
      out.add(i < 0
          ? _SrcsetCandidate(t, '')
          : _SrcsetCandidate(t.substring(0, i), t.substring(i).trim()));
    }
    return out;
  }
}

class HtmlAssetDocument {
  HtmlAssetDocument._(this._document, this._refs, this.baseHref);

  factory HtmlAssetDocument.parse(String source) {
    final doc = html_parser.parse(source);
    final base = doc.querySelector('base[href]')?.attributes['href'];
    final refs = <_AttributeRef>[];
    for (final el in doc.querySelectorAll(_selector)) {
      for (final attr in _attributesFor(el)) {
        if (el.attributes.containsKey(attr.$1)) {
          refs.add(_AttributeRef(el, attr.$1, isSrcset: attr.$2));
        }
      }
    }
    return HtmlAssetDocument._(doc, refs, base);
  }

  static const String _selector =
      'img, source, script[src], link[href], video, audio';
  static const Set<String> _assetRels = {
    'stylesheet',
    'icon',
    'shortcut',
    'apple-touch-icon',
    'preload',
    'modulepreload',
    'manifest',
  };

  final dom.Document _document;
  final List<_AttributeRef> _refs;
  final String? baseHref;

  static List<(String, bool)> _attributesFor(dom.Element e) {
    switch (e.localName) {
      case 'img':
      case 'source':
        return const [('src', false), ('srcset', true)];
      case 'script':
        return const [('src', false)];
      case 'link':
        final rels =
            (e.attributes['rel'] ?? '').toLowerCase().split(RegExp(r'\s+'));
        return rels.any(_assetRels.contains)
            ? const [('href', false)]
            : const [];
      case 'video':
        return const [('poster', false), ('src', false)];
      case 'audio':
        return const [('src', false)];
      default:
        return const [];
    }
  }

  Set<String> get rawUrls {
    final out = <String>{};
    for (final r in _refs) {
      final v = r.element.attributes[r.attribute];
      if (v == null) continue;
      if (r.isSrcset) {
        out.addAll(_SrcsetCandidate.parse(v).map((c) => c.url));
      } else {
        out.add(v.trim());
      }
    }
    return out;
  }

  void rewrite(Map<String, String> rawToLocal) {
    for (final r in _refs) {
      final v = r.element.attributes[r.attribute];
      if (v == null) continue;
      var changed = false;
      if (r.isSrcset) {
        final rebuilt = _SrcsetCandidate.parse(v).map((c) {
          final local = rawToLocal[c.url];
          if (local != null) changed = true;
          final url = local ?? c.url;
          return c.descriptor.isEmpty ? url : '$url ${c.descriptor}';
        }).join(', ');
        if (changed) r.element.attributes[r.attribute] = rebuilt;
      } else {
        final local = rawToLocal[v.trim()];
        if (local != null) {
          r.element.attributes[r.attribute] = local;
          changed = true;
        }
      }
      if (changed) {
        r.element.attributes.remove('integrity');
        r.element.attributes.remove('crossorigin');
      }
    }
    _document.querySelector('base[href]')?.remove();
  }

  String toHtml() {
    final html = _document.outerHtml;
    return RegExp(r'^\s*<!doctype', caseSensitive: false).hasMatch(html)
        ? html
        : '<!DOCTYPE html>\n$html';
  }
}
