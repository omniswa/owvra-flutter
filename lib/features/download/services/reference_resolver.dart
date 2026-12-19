import 'package:owvra/core/config/app_config.dart';

class ReferenceResolver {
  const ReferenceResolver(
      {required this.originHost, this.whitelistedHosts = const <String>{}});

  factory ReferenceResolver.fromConfig() => ReferenceResolver(
        originHost: AppConfig.assetBase.host,
        whitelistedHosts: AppConfig.whitelistedHosts,
      );

  final String originHost;
  final Set<String> whitelistedHosts;

  static const Set<String> _httpSchemes = <String>{'http', 'https'};

  Uri? resolve(String raw, Uri base) {
    final value = raw.trim();
    if (value.isEmpty || value.startsWith('#')) return null;
    final Uri parsed;
    try {
      parsed = Uri.parse(value);
    } on FormatException {
      return null;
    }
    if (parsed.hasScheme && !_httpSchemes.contains(parsed.scheme)) return null;
    final resolved = base.resolveUri(parsed).removeFragment();
    if (!_httpSchemes.contains(resolved.scheme) || resolved.host.isEmpty) {
      return null;
    }
    final host = resolved.host.toLowerCase();
    if (host != originHost.toLowerCase() && !whitelistedHosts.contains(host)) {
      return null;
    }
    return resolved;
  }
}
