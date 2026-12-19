import 'package:flutter/foundation.dart';

@immutable
class DownloadProgress {
  const DownloadProgress({required this.received, this.total});

  static const DownloadProgress zero = DownloadProgress(received: 0);

  final int received;

  final int? total;

  double? get fraction {
    final t = total;
    if (t == null || t <= 0) return null;
    return (received / t).clamp(0.0, 1.0);
  }
}
