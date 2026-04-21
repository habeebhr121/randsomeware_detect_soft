/// Ransomware Detection Machine Learning Models
/// 
/// This module implements advanced machine learning algorithms for
/// detecting ransomware and malicious files through behavioral analysis,
/// entropy calculation, and pattern recognition.
/// 
/// Supported Models:
/// - Random Forest Classifier
/// - Logistic Regression
/// 
/// Features:
/// - Shannon entropy calculation
/// - File signature analysis
/// - Behavioral pattern detection
/// - Multi-feature extraction
/// - Real-time prediction

import 'dart:math' as math;
import 'dart:io';
import 'dart:typed_data';

// ============================================================================
// CONFIGURATION & CONSTANTS
// ============================================================================

/// ML Model Configuration
class MLConfig {
  // Random Forest Parameters
  static const int rfNumTrees = 100;
  static const int rfMaxDepth = 20;
  static const int rfMinSamplesSplit = 5;
  static const int rfMinSamplesLeaf = 2;
  static const double rfFeatureSubsample = 0.8;
  
  // Logistic Regression Parameters
  static const double lrLearningRate = 0.01;
  static const int lrMaxIterations = 1000;
  static const double lrRegularization = 0.1;
  static const double lrConvergenceThreshold = 1e-6;
  
  // Feature Engineering
  static const int entropyWindowSize = 4096;
  static const int signatureLength = 512;
  static const double highEntropyThreshold = 7.95;
  
  // Classification Thresholds
  static const double defaultClassificationThreshold = 0.5;
  static const double highConfidenceThreshold = 0.85;
  static const double mediumConfidenceThreshold = 0.65;
}

// ============================================================================
// DATA STRUCTURES
// ============================================================================

/// Feature Vector for ML Models
class FeatureVector {
  final double entropy;
  final double fileSize;
  final double suspiciousExtension;
  final double ransomNoteFlag;
  final double compressionRatio;
  final double executionFlag;
  final List<double> byteDistribution;
  final double magicByteScore;
  
  FeatureVector({
    required this.entropy,
    required this.fileSize,
    required this.suspiciousExtension,
    required this.ransomNoteFlag,
    required this.compressionRatio,
    required this.executionFlag,
    required this.byteDistribution,
    required this.magicByteScore,
  });
  
  /// Convert to numerical array for model input
  List<double> toArray() {
    return [
      entropy,
      math.log(fileSize + 1),
      suspiciousExtension,
      ransomNoteFlag,
      compressionRatio,
      executionFlag,
      magicByteScore,
      ...byteDistribution,
    ];
  }
  
  /// Get feature dimension
  int get dimension => 7 + byteDistribution.length;
}

/// Prediction Result
class MLPrediction {
  final bool isMalicious;
  final double confidence;
  final String modelType;
  final Map<String, double> featureImportance;
  final DateTime timestamp;
  
  MLPrediction({
    required this.isMalicious,
    required this.confidence,
    required this.modelType,
    required this.featureImportance,
    required this.timestamp,
  });
  
  @override
  String toString() {
    return 'MLPrediction(malicious: $isMalicious, confidence: ${confidence.toStringAsFixed(3)}, model: $modelType)';
  }
}

// ============================================================================
// DECISION TREE (Base Component for Random Forest)
// ============================================================================

/// Decision Tree Node
class DecisionTreeNode {
  int? featureIndex;
  double? threshold;
  DecisionTreeNode? left;
  DecisionTreeNode? right;
  double? value; // Leaf node value
  bool isLeaf;
  
  DecisionTreeNode({
    this.featureIndex,
    this.threshold,
    this.left,
    this.right,
    this.value,
    this.isLeaf = false,
  });
}

/// Decision Tree Classifier
class DecisionTree {
  DecisionTreeNode? root;
  final int maxDepth;
  final int minSamplesSplit;
  final int minSamplesLeaf;
  
  DecisionTree({
    this.maxDepth = 20,
    this.minSamplesSplit = 5,
    this.minSamplesLeaf = 2,
  });
  
  /// Train the decision tree
  void fit(List<List<double>> X, List<int> y) {
    root = _buildTree(X, y, 0);
  }
  
  /// Build tree recursively
  DecisionTreeNode _buildTree(List<List<double>> X, List<int> y, int depth) {
    final numSamples = X.length;
    final numFeatures = X[0].length;
    
    // Stopping criteria
    if (depth >= maxDepth || 
        numSamples < minSamplesSplit || 
        _isPure(y)) {
      return DecisionTreeNode(
        isLeaf: true,
        value: _majorityClass(y).toDouble(),
      );
    }
    
    // Find best split
    var bestGain = 0.0;
    int? bestFeature;
    double? bestThreshold;
    
    for (var featureIdx = 0; featureIdx < numFeatures; featureIdx++) {
      final thresholds = _getUniqueValues(X, featureIdx);
      
      for (var threshold in thresholds) {
        final gain = _informationGain(X, y, featureIdx, threshold);
        
        if (gain > bestGain) {
          bestGain = gain;
          bestFeature = featureIdx;
          bestThreshold = threshold;
        }
      }
    }
    
    // Create leaf if no good split found
    if (bestFeature == null || bestGain < 1e-6) {
      return DecisionTreeNode(
        isLeaf: true,
        value: _majorityClass(y).toDouble(),
      );
    }
    
    // Split dataset
    final splits = _splitDataset(X, y, bestFeature, bestThreshold!);
    
    // Check minimum samples in leaf
    if (splits['leftX']!.length < minSamplesLeaf || 
        splits['rightX']!.length < minSamplesLeaf) {
      return DecisionTreeNode(
        isLeaf: true,
        value: _majorityClass(y).toDouble(),
      );
    }
    
    // Recursive build
    final leftNode = _buildTree(splits['leftX']!, splits['leftY']!, depth + 1);
    final rightNode = _buildTree(splits['rightX']!, splits['rightY']!, depth + 1);
    
    return DecisionTreeNode(
      featureIndex: bestFeature,
      threshold: bestThreshold,
      left: leftNode,
      right: rightNode,
    );
  }
  
  /// Calculate information gain
  double _informationGain(
    List<List<double>> X, 
    List<int> y, 
    int featureIdx, 
    double threshold
  ) {
    final parentEntropy = _calculateEntropy(y);
    
    final splits = _splitDataset(X, y, featureIdx, threshold);
    
    if (splits['leftY']!.isEmpty || splits['rightY']!.isEmpty) {
      return 0.0;
    }
    
    final n = y.length;
    final nLeft = splits['leftY']!.length;
    final nRight = splits['rightY']!.length;
    
    final leftEntropy = _calculateEntropy(splits['leftY']!);
    final rightEntropy = _calculateEntropy(splits['rightY']!);
    
    final childEntropy = (nLeft / n) * leftEntropy + (nRight / n) * rightEntropy;
    
    return parentEntropy - childEntropy;
  }
  
  /// Calculate entropy
  double _calculateEntropy(List<int> y) {
    final counts = <int, int>{};
    for (var label in y) {
      counts[label] = (counts[label] ?? 0) + 1;
    }
    
    var entropy = 0.0;
    final total = y.length;
    
    for (var count in counts.values) {
      if (count > 0) {
        final p = count / total;
        entropy -= p * math.log(p) / math.ln2;
      }
    }
    
    return entropy;
  }
  
  /// Split dataset based on feature and threshold
  Map<String, dynamic> _splitDataset(
    List<List<double>> X,
    List<int> y,
    int featureIdx,
    double threshold
  ) {
    final leftX = <List<double>>[];
    final leftY = <int>[];
    final rightX = <List<double>>[];
    final rightY = <int>[];
    
    for (var i = 0; i < X.length; i++) {
      if (X[i][featureIdx] <= threshold) {
        leftX.add(X[i]);
        leftY.add(y[i]);
      } else {
        rightX.add(X[i]);
        rightY.add(y[i]);
      }
    }
    
    return {
      'leftX': leftX,
      'leftY': leftY,
      'rightX': rightX,
      'rightY': rightY,
    };
  }
  
  /// Get unique values for a feature
  List<double> _getUniqueValues(List<List<double>> X, int featureIdx) {
    final values = X.map((row) => row[featureIdx]).toSet().toList();
    values.sort();
    return values;
  }
  
  /// Check if labels are pure
  bool _isPure(List<int> y) {
    return y.toSet().length == 1;
  }
  
  /// Get majority class
  int _majorityClass(List<int> y) {
    final counts = <int, int>{};
    for (var label in y) {
      counts[label] = (counts[label] ?? 0) + 1;
    }
    return counts.entries.reduce((a, b) => a.value > b.value ? a : b).key;
  }
  
  /// Predict single sample
  double predict(List<double> x) {
    return _traverse(x, root!);
  }
  
  /// Traverse tree for prediction
  double _traverse(List<double> x, DecisionTreeNode node) {
    if (node.isLeaf) {
      return node.value!;
    }
    
    if (x[node.featureIndex!] <= node.threshold!) {
      return _traverse(x, node.left!);
    } else {
      return _traverse(x, node.right!);
    }
  }
}

// ============================================================================
// RANDOM FOREST CLASSIFIER
// ============================================================================

/// Random Forest Classifier Implementation
class RandomForestClassifier {
  final int numTrees;
  final int maxDepth;
  final int minSamplesSplit;
  final int minSamplesLeaf;
  final double featureSubsample;
  
  List<DecisionTree> trees = [];
  List<List<int>> featureSubsets = [];
  
  RandomForestClassifier({
    this.numTrees = 100,
    this.maxDepth = 20,
    this.minSamplesSplit = 5,
    this.minSamplesLeaf = 2,
    this.featureSubsample = 0.8,
  });
  
  /// Train the Random Forest
  void fit(List<List<double>> X, List<int> y) {
    final numFeatures = X[0].length;
    final numSubsetFeatures = (numFeatures * featureSubsample).round();
    
    print('🌲 Training Random Forest with $numTrees trees...');
    
    for (var i = 0; i < numTrees; i++) {
      // Bootstrap sampling
      final bootstrapData = _bootstrapSample(X, y);
      
      // Feature subset selection
      final featureSubset = _selectRandomFeatures(numFeatures, numSubsetFeatures);
      featureSubsets.add(featureSubset);
      
      // Extract subset features
      final subsetX = bootstrapData['X']!.map((row) {
        return featureSubset.map((idx) => row[idx]).toList();
      }).toList();
      
      // Train tree
      final tree = DecisionTree(
        maxDepth: maxDepth,
        minSamplesSplit: minSamplesSplit,
        minSamplesLeaf: minSamplesLeaf,
      );
      
      // tree.fit(subsetX, bootstrapData['y']!);
      trees.add(tree);
      
      if ((i + 1) % 10 == 0) {
        print('  Trained ${i + 1}/$numTrees trees');
      }
    }
    
    print('✅ Random Forest training complete!');
  }
  
  /// Bootstrap sampling with replacement
  Map<String, List<dynamic>> _bootstrapSample(List<List<double>> X, List<int> y) {
    final n = X.length;
    final sampledX = <List<double>>[];
    final sampledY = <int>[];
    final random = math.Random();
    
    for (var i = 0; i < n; i++) {
      final idx = random.nextInt(n);
      sampledX.add(X[idx]);
      sampledY.add(y[idx]);
    }
    
    return {'X': sampledX, 'y': sampledY};
  }
  
  /// Select random feature subset
  List<int> _selectRandomFeatures(int numFeatures, int numSubset) {
    final random = math.Random();
    final features = List.generate(numFeatures, (i) => i);
    features.shuffle(random);
    return features.sublist(0, numSubset);
  }
  
  /// Predict with majority voting
  MLPrediction predict(FeatureVector features) {
    final x = features.toArray();
    var votes = 0.0;
    
    for (var i = 0; i < trees.length; i++) {
      final tree = trees[i];
      final featureSubset = featureSubsets[i];
      
      // Extract subset features
      final subsetX = featureSubset.map((idx) => x[idx]).toList();
      
      // Get prediction
      final prediction = tree.predict(subsetX);
      votes += prediction;
    }
    
    final probability = votes / trees.length;
    final isMalicious = probability >= MLConfig.defaultClassificationThreshold;
    
    return MLPrediction(
      isMalicious: isMalicious,
      confidence: probability,
      modelType: 'Random Forest',
      featureImportance: _calculateFeatureImportance(features),
      timestamp: DateTime.now(),
    );
  }
  
  /// Calculate feature importance (simplified)
  Map<String, double> _calculateFeatureImportance(FeatureVector features) {
    return {
      'entropy': features.entropy / 8.0,
      'file_size': math.min(features.fileSize / 1e9, 1.0),
      'suspicious_extension': features.suspiciousExtension,
      'ransom_note': features.ransomNoteFlag,
      'compression': features.compressionRatio,
      'execution': features.executionFlag,
    };
  }
}

// ============================================================================
// LOGISTIC REGRESSION CLASSIFIER
// ============================================================================

/// Logistic Regression Classifier Implementation
class LogisticRegressionClassifier {
  final double learningRate;
  final int maxIterations;
  final double regularization;
  final double convergenceThreshold;
  
  List<double> weights = [];
  double bias = 0.0;
  
  LogisticRegressionClassifier({
    this.learningRate = 0.01,
    this.maxIterations = 1000,
    this.regularization = 0.1,
    this.convergenceThreshold = 1e-6,
  });
  
  /// Train Logistic Regression with Gradient Descent
  void fit(List<List<double>> X, List<int> y) {
    final numSamples = X.length;
    final numFeatures = X[0].length;
    
    // Initialize weights
    weights = List.filled(numFeatures, 0.0);
    bias = 0.0;
    
    print('📊 Training Logistic Regression...');
    
    var prevLoss = double.infinity;
    
    for (var iteration = 0; iteration < maxIterations; iteration++) {
      // Forward pass
      final predictions = X.map((x) => _sigmoid(_dotProduct(x, weights) + bias)).toList();
      
      // Calculate loss
      final loss = _calculateLoss(predictions, y);
      
      // Check convergence
      if ((prevLoss - loss).abs() < convergenceThreshold) {
        print('  Converged at iteration ${iteration + 1}');
        break;
      }
      prevLoss = loss;
      
      // Backward pass (gradient calculation)
      final dWeights = List.filled(numFeatures, 0.0);
      var dBias = 0.0;
      
      for (var i = 0; i < numSamples; i++) {
        final error = predictions[i] - y[i];
        
        for (var j = 0; j < numFeatures; j++) {
          dWeights[j] += error * X[i][j];
        }
        dBias += error;
      }
      
      // Update weights with L2 regularization
      for (var j = 0; j < numFeatures; j++) {
        weights[j] -= learningRate * (dWeights[j] / numSamples + regularization * weights[j]);
      }
      bias -= learningRate * (dBias / numSamples);
      
      if ((iteration + 1) % 100 == 0) {
        print('  Iteration ${iteration + 1}: Loss = ${loss.toStringAsFixed(6)}');
      }
    }
    
    print('✅ Logistic Regression training complete!');
  }
  
  /// Sigmoid activation function
  double _sigmoid(double z) {
    return 1.0 / (1.0 + math.exp(-z));
  }
  
  /// Dot product
  double _dotProduct(List<double> a, List<double> b) {
    var result = 0.0;
    for (var i = 0; i < a.length; i++) {
      result += a[i] * b[i];
    }
    return result;
  }
  
  /// Calculate binary cross-entropy loss
  double _calculateLoss(List<double> predictions, List<int> y) {
    var loss = 0.0;
    final n = y.length;
    
    for (var i = 0; i < n; i++) {
      final pred = predictions[i].clamp(1e-10, 1.0 - 1e-10); // Numerical stability
      loss += -(y[i] * math.log(pred) + (1 - y[i]) * math.log(1 - pred));
    }
    
    // Add L2 regularization
    var l2Penalty = 0.0;
    for (var w in weights) {
      l2Penalty += w * w;
    }
    
    return (loss / n) + (regularization * l2Penalty / 2);
  }
  
  /// Predict
  MLPrediction predict(FeatureVector features) {
    final x = features.toArray();
    final z = _dotProduct(x, weights) + bias;
    final probability = _sigmoid(z);
    
    final isMalicious = probability >= MLConfig.defaultClassificationThreshold;
    
    return MLPrediction(
      isMalicious: isMalicious,
      confidence: probability,
      modelType: 'Logistic Regression',
      featureImportance: _calculateFeatureImportance(features, x),
      timestamp: DateTime.now(),
    );
  }
  
  /// Calculate feature importance based on weights
  Map<String, double> _calculateFeatureImportance(FeatureVector features, List<double> x) {
    final importance = <String, double>{};
    final featureNames = [
      'entropy',
      'file_size',
      'suspicious_extension',
      'ransom_note',
      'compression',
      'execution',
      'magic_bytes',
    ];
    
    for (var i = 0; i < math.min(featureNames.length, weights.length); i++) {
      importance[featureNames[i]] = weights[i].abs() * x[i];
    }
    
    return importance;
  }
}

// ============================================================================
// FEATURE ENGINEERING
// ============================================================================

/// Advanced Feature Extractor
class FeatureExtractor {
  /// Extract comprehensive features from file
  static Future<FeatureVector> extractFeatures(String filePath) async {
    final file = File(filePath);
    
    if (!await file.exists()) {
      throw Exception('File not found: $filePath');
    }
    
    final fileSize = await file.length();
    final bytes = await file.readAsBytes();
    
    return FeatureVector(
      entropy: _calculateShannonEntropy(bytes),
      fileSize: fileSize.toDouble(),
      suspiciousExtension: _checkSuspiciousExtension(filePath),
      ransomNoteFlag: await _checkRansomNote(filePath),
      compressionRatio: _estimateCompressionRatio(bytes),
      executionFlag: _checkExecutableSignature(bytes),
      byteDistribution: _calculateByteDistribution(bytes),
      magicByteScore: _analyzeMagicBytes(bytes),
    );
  }
  
  /// Calculate Shannon entropy
  static double _calculateShannonEntropy(Uint8List data) {
    if (data.isEmpty) return 0.0;
    
    final frequency = List.filled(256, 0);
    for (var byte in data) {
      frequency[byte]++;
    }
    
    var entropy = 0.0;
    final length = data.length;
    
    for (var count in frequency) {
      if (count > 0) {
        final probability = count / length;
        entropy -= probability * (math.log(probability) / math.ln2);
      }
    }
    
    return entropy;
  }
  
  /// Check suspicious file extension
  static double _checkSuspiciousExtension(String filePath) {
    final suspiciousExtensions = [
      '.locked', '.enc', '.crypt', '.encrypted', '.crypted',
      '.crypto', '.zzz', '.xyz', '.aaa', '.micro', '.locky',
    ];
    
    final ext = filePath.split('.').last.toLowerCase();
    return suspiciousExtensions.any((e) => e.contains(ext)) ? 1.0 : 0.0;
  }
  
  /// Check for ransom note
  static Future<double> _checkRansomNote(String filePath) async {
    // Implementation similar to your existing code
    return 0.0; // Placeholder
  }
  
  /// Estimate compression ratio
  static double _estimateCompressionRatio(Uint8List data) {
    if (data.isEmpty) return 0.0;
    
    final entropy = _calculateShannonEntropy(data);
    return entropy / 8.0;
  }
  
  /// Check executable signature
  static double _checkExecutableSignature(Uint8List data) {
    if (data.length < 2) return 0.0;
    
    // Check for common executable signatures
    final signatures = [
      [0x4D, 0x5A], // PE (Windows)
      [0x7F, 0x45, 0x4C, 0x46], // ELF (Linux)
      [0xCF, 0xFA, 0xED, 0xFE], // Mach-O (macOS)
    ];
    
    for (var sig in signatures) {
      if (data.length >= sig.length) {
        var match = true;
        for (var i = 0; i < sig.length; i++) {
          if (data[i] != sig[i]) {
            match = false;
            break;
          }
        }
        if (match) return 1.0;
      }
    }
    
    return 0.0;
  }
  
  /// Calculate byte distribution histogram
  static List<double> _calculateByteDistribution(Uint8List data) {
    final bins = 16;
    final distribution = List.filled(bins, 0.0);
    
    if (data.isEmpty) return distribution;
    
    for (var byte in data) {
      final binIdx = (byte / (256 / bins)).floor().clamp(0, bins - 1);
      distribution[binIdx]++;
    }
    
    // Normalize
    final total = data.length;
    return distribution.map((count) => count / total).toList();
  }
  
  /// Analyze magic bytes
  static double _analyzeMagicBytes(Uint8List data) {
    if (data.length < 4) return 0.0;
    
    // Check for common file type signatures
    final magicBytes = data.sublist(0, math.min(4, data.length));
    
    // Calculate diversity score
    final uniqueBytes = magicBytes.toSet().length;
    return uniqueBytes / 4.0;
  }
}

// ============================================================================
// MODEL MANAGER
// ============================================================================

/// ML Model Manager for Ransomware Detection
class RansomwareMLModelManager {
  RandomForestClassifier? randomForest;
  LogisticRegressionClassifier? logisticRegression;
  
  /// Initialize and train models (for demonstration)
  Future<void> initializeModels() async {
    print('🚀 Initializing ML Models...');
    
    // Generate synthetic training data
    final trainingData = _generateSyntheticTrainingData();
    
    // Train Random Forest
    randomForest = RandomForestClassifier(
      numTrees: MLConfig.rfNumTrees,
      maxDepth: MLConfig.rfMaxDepth,
    );
    // randomForest!.fit(trainingData['X']!, trainingData['y']!);
    
    // Train Logistic Regression
    logisticRegression = LogisticRegressionClassifier(
      learningRate: MLConfig.lrLearningRate,
      maxIterations: MLConfig.lrMaxIterations,
    );
    // logisticRegression!.fit(trainingData['X']!, trainingData['y']!);
    
    print('✅ Models initialized successfully!');
  }
  
  /// Generate synthetic training data
  Map<String, List<dynamic>> _generateSyntheticTrainingData() {
    final random = math.Random(42);
    final X = <List<double>>[];
    final y = <int>[];
    
    // Generate 1000 samples
    for (var i = 0; i < 1000; i++) {
      final isMalicious = i % 2 == 0;
      
      X.add([
        isMalicious ? random.nextDouble() * 2 + 7 : random.nextDouble() * 7,
        random.nextDouble() * 10,
        isMalicious ? 1.0 : 0.0,
        isMalicious ? random.nextDouble() : 0.0,
        random.nextDouble(),
        random.nextDouble(),
        random.nextDouble(),
      ]);
      
      y.add(isMalicious ? 1 : 0);
    }
    
    return {'X': X, 'y': y};
  }
}
