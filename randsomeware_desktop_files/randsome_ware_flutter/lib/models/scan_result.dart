class ScanResult {
  final String filePath;
  final bool isMalicious;
  final double confidence;
  final String reason;
  final double entropy;
  final int fileSize;
  final DateTime timestamp;

  ScanResult({
    required this.filePath,
    required this.isMalicious,
    required this.confidence,
    required this.reason,
    required this.entropy,
    required this.fileSize,
    required this.timestamp,
  });

  String get fileName => filePath.split('/').last;
  
  String get status => isMalicious ? 'Malicious' : 'Safe';
  
  String get confidencePercent => '${(confidence * 100).toStringAsFixed(1)}%';
  
  String get fileSizeFormatted {
    if (fileSize < 1024) return '$fileSize B';
    if (fileSize < 1024 * 1024) return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    if (fileSize < 1024 * 1024 * 1024) return '${(fileSize / 1024 / 1024).toStringAsFixed(1)} MB';
    return '${(fileSize / 1024 / 1024 / 1024).toStringAsFixed(1)} GB';
  }
}
