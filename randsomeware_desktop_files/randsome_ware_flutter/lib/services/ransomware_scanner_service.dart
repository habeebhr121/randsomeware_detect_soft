import 'dart:io';
import 'dart:math' as math;
import 'dart:convert';
import '../models/scan_result.dart';
import '../screens/model_settings_screen.dart';  // ← Import to access ModelState

class RansomwareScannerService {
  // Suspicious extensions list
  final List<String> _suspiciousExtensions = [
    '.locked', '.enc', '.crypt', '.encrypted', 
    '.crypted', '.crypto', '.zzz', '.xyz', '.aaa',
    '.micro', '.teslacrypt', '.vvv', '.exx', '.ezz',
    '.cerber', '.locky', '.zepto', '.odin', '.shit',
    '.isis', '.vault', '.petya', '.cobra', '.ecc'
  ];

  // Ransom note keywords
  final List<String> _ransomKeywords = [
    "encrypted", "bitcoin", "btc", "ransom", 
    "decrypt", "recover", "payment", "restore",
    "pay", "unlock", "key", "private", "wallet",
    "restore files", "your files", "decryption",
    "crypto", "money", "instruction"
  ];

  // Check for ransom note keywords
  bool _containsRansomKeywords(String filepath) {
    try {
      final file = File(filepath);
      if (file.lengthSync() > 100 * 1024) return false;
      
      final content = file.readAsStringSync(encoding: latin1).toLowerCase();
      int keywordCount = 0;
      
      for (var keyword in _ransomKeywords) {
        if (content.contains(keyword)) {
          keywordCount++;
        }
      }
      
      return keywordCount >= 2;
    } catch (e) {
      return false;
    }
  }

  // Calculate Shannon entropy
  double _calculateEntropy(List<int> data) {
    if (data.isEmpty) return 0.0;
    
    final Map<int, int> counter = {};
    for (var byte in data) {
      counter[byte] = (counter[byte] ?? 0) + 1;
    }
    
    final total = data.length;
    double entropy = 0.0;
    
    for (var count in counter.values) {
      final p = count / total;
      entropy -= p * (math.log(p) / math.ln2);
    }
    
    return entropy;
  }

  // Extract features from a file
  Map<String, dynamic> extractFeatures(String filepath) {
    try {
      final file = File(filepath);
      final size = file.lengthSync();
      final filename = filepath.split(Platform.pathSeparator).last;
      final ext = '.' + filename.split('.').last.toLowerCase();
      
      final suspiciousExt = _suspiciousExtensions.contains(ext) ? 1 : 0;
      
      int ransomFlag = 0;
      if (ext == '.txt' && filename.toLowerCase().startsWith('readme')) {
        ransomFlag = _containsRansomKeywords(filepath) ? 1 : 0;
      }
      
      double entropy = 0.0;
      try {
        final bytesToRead = math.min(4096, size);
        final fileHandle = file.openSync();
        final bytes = fileHandle.readSync(bytesToRead);
        fileHandle.closeSync();
        entropy = _calculateEntropy(bytes);
      } catch (e) {
        entropy = 0.0;
      }
      
      return {
        'log_size': math.log(size + 1),
        'entropy': entropy,
        'suspicious_ext': suspiciousExt,
        'ransom_flag': ransomFlag,
        'size': size,
      };
    } catch (e) {
      return {
        'log_size': 0.0,
        'entropy': 0.0,
        'suspicious_ext': 0,
        'ransom_flag': 0,
        'size': 0,
      };
    }
  }

  // Scan file with model-specific logic
  ScanResult scanFile(String filepath) {
    final currentModel = ModelState.selectedModel;  // ← Get current model from global state
    final features = extractFeatures(filepath);
    final entropy = features['entropy'] as double;
    final suspiciousExt = features['suspicious_ext'] as int;
    final ransomFlag = features['ransom_flag'] as int;
    final size = features['size'] as int;
    
    bool isMalicious = false;
    double confidence = 0.0;
    String reason = '';
    
    // === RANDOM FOREST: No entropy filtering ===
    if (currentModel == MLModel.randomForest) {
      if (ransomFlag == 1) {
        isMalicious = true;
        confidence = 0.95;
        reason = '🚨 Ransom note detected [RF]';
      } else if (suspiciousExt == 1) {
        isMalicious = true;
        confidence = 0.85;
        reason = '⚠️ Suspicious extension [RF]';
      }
    }
    // === LOGISTIC REGRESSION: Uses entropy >7.95 ===
    else if (currentModel == MLModel.logisticRegression) {
      if (ransomFlag == 1) {
        isMalicious = true;
        confidence = 0.98;
        reason = '🚨 Ransom note detected [LR]';
      } else if (entropy >= 7.95 && suspiciousExt == 1) {
        isMalicious = true;
        confidence = 0.92;
        reason = '🔥 High entropy + suspicious extension [LR]';
      } else if (entropy >= 7.95) {
        isMalicious = true;
        confidence = 0.78;
        reason = '📊 High entropy detected (${entropy.toStringAsFixed(2)}) [LR]';
      } else if (suspiciousExt == 1) {
        isMalicious = true;
        confidence = 0.82;
        reason = '⚠️ Suspicious extension [LR]';
      }
    }
    
    if (isMalicious) {
      print('🔴 THREAT: ${filepath.split(Platform.pathSeparator).last} | $reason | Entropy: ${entropy.toStringAsFixed(2)}');
    }
    
    return ScanResult(
      filePath: filepath,
      isMalicious: isMalicious,
      confidence: confidence,
      reason: reason.isEmpty ? 'No threat detected' : reason,
      entropy: entropy,
      fileSize: size,
      timestamp: DateTime.now(),
    );
  }

  // Scan directory recursively
  Stream<ScanResult> scanDirectory(String directoryPath) async* {
    final currentModel = ModelState.selectedModel;
    
    final dir = Directory(directoryPath);
    
    if (!await dir.exists()) {
      print('❌ Directory does not exist: $directoryPath');
      return;
    }
    
    print('🔍 Starting scan with ${currentModel == MLModel.randomForest ? "Random Forest" : "Logistic Regression"}');
    
    await for (var entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        try {
          final result = scanFile(entity.path);
          yield result;
        } catch (e) {
          continue;
        }
      }
    }
    
    print('✅ Scan completed');
  }
}
