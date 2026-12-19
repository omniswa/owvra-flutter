abstract final class AppConfig {
  static const String assetBaseUrl = 'https://owvra.github.io/';
  static const String catalogFileName = 'contents.json';

  static final Uri assetBase = Uri.parse(assetBaseUrl);
  static String get catalogUrl => assetBase.resolve(catalogFileName).toString();
  static const Set<String> whitelistedHosts = <String>{};

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 60);
  static const int maxConcurrentDownloads = 4;
  static const int maxCssNestingDepth = 3;
  static const int maxAssetsPerContent = 500;
  static const Duration progressThrottle = Duration(milliseconds: 80);

  static const int coverCacheWidthPx = 600;
  static const double gridMaxCrossAxisExtent = 200;
  static const double gridAspectRatio = 0.68;
  static const String viewerChannel = 'ViewerBridge';
}
