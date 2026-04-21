import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import '../services/ransomware_scanner_service.dart';
import '../services/message_service.dart';
import '../models/scan_result.dart';
import 'model_settings_screen.dart';

class SecurityScanScreen extends StatefulWidget {
  const SecurityScanScreen({super.key});

  @override
  State<SecurityScanScreen> createState() => _SecurityScanScreenState();
}

class _SecurityScanScreenState extends State<SecurityScanScreen> with TickerProviderStateMixin {
  final RansomwareScannerService _scanner = RansomwareScannerService();
  final TextEditingController _pathController = TextEditingController();
  
  bool _isScanning = false;
  int _scannedFiles = 0;
  int _totalFiles = 0;
  int _detectedThreats = 0;
  int _bytesProcessed = 0;
  DateTime? _scanStartTime;
  String _elapsedTime = '0s';
  Timer? _timerUpdate;
  
  List<ScanResult> _scanResults = [];
  Set<int> _selectedIndices = {};
  StreamSubscription<ScanResult>? _scanSubscription;
  
  late AnimationController _scanningAnimationController;
  late AnimationController _pulseAnimationController;
  late Animation<double> _scanningAnimation;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    
    _scanningAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
    
    _scanningAnimation = Tween<double>(begin: 0, end: 1).animate(_scanningAnimationController);
    
    _pulseAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _pulseAnimationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pathController.dispose();
    _timerUpdate?.cancel();
    _scanSubscription?.cancel();
    _scanningAnimationController.dispose();
    _pulseAnimationController.dispose();
    super.dispose();
  }

  Future<void> _pickDirectory() async {
    String? selectedDirectory = await FilePicker.platform.getDirectoryPath();
    
    if (selectedDirectory != null) {
      setState(() {
        _pathController.text = selectedDirectory;
      });
    }
  }

  Future<void> _startScan() async {
    final path = _pathController.text.trim();
    
    if (path.isEmpty) {
      _showMessage('Please select a directory to scan', Colors.orange);
      return;
    }
    
    if (!await Directory(path).exists()) {
      _showMessage('Directory does not exist', Colors.red);
      return;
    }

    setState(() {
      _isScanning = true;
      _scannedFiles = 0;
      _totalFiles = 0;
      _detectedThreats = 0;
      _bytesProcessed = 0;
      _scanResults.clear();
      _selectedIndices.clear();
      _scanStartTime = DateTime.now();
    });

    await _countFiles(path);

    _timerUpdate = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_scanStartTime != null) {
        final elapsed = DateTime.now().difference(_scanStartTime!);
        setState(() {
          _elapsedTime = _formatDuration(elapsed);
        });
      }
    });

    _scanSubscription = _scanner.scanDirectory(path).listen(
      (result) {
        setState(() {
          _scannedFiles++;
          _bytesProcessed += result.fileSize;
          
          if (result.isMalicious) {
            _scanResults.add(result);
            _detectedThreats++;
            
            // Add message for first threat
            if (_detectedThreats == 1) {
              MessageService().addThreatDetected(
                result.fileName,
                path,
                1,
              );
            }
          }
        });
      },
      onDone: () {
        setState(() {
          _isScanning = false;
        });
        _timerUpdate?.cancel();
        
        // Add scan complete message
        MessageService().addScanComplete(
          path,
          _scannedFiles,
          _detectedThreats,
        );
        
        _showMessage('Scan completed! Found $_detectedThreats threats', 
          _detectedThreats > 0 ? Colors.red : Colors.green);
      },
      onError: (error) {
        setState(() {
          _isScanning = false;
        });
        _timerUpdate?.cancel();
        _showMessage('Scan error: $error', Colors.red);
      },
    );
  }

  void _stopScan() {
    _scanSubscription?.cancel();
    _timerUpdate?.cancel();
    setState(() {
      _isScanning = false;
    });
    _showMessage('Scan stopped by user', Colors.orange);
  }

  Future<void> _countFiles(String path) async {
    final dir = Directory(path);
    int count = 0;
    
    await for (var entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        count++;
      }
    }
    
    setState(() {
      _totalFiles = count;
    });
  }

  void _toggleSelection(int index) {
    setState(() {
      if (_selectedIndices.contains(index)) {
        _selectedIndices.remove(index);
      } else {
        _selectedIndices.add(index);
      }
    });
  }

  void _selectAll() {
    setState(() {
      if (_selectedIndices.length == _scanResults.length) {
        _selectedIndices.clear();
      } else {
        _selectedIndices = Set.from(List.generate(_scanResults.length, (index) => index));
      }
    });
  }

  Future<void> _quarantineSelected() async {
    if (_selectedIndices.isEmpty) {
      _showMessage('Please select files to quarantine', Colors.orange);
      return;
    }

    final home = Platform.environment['HOME'] ?? '/Users/Habeeb';
    final quarantineDir = Directory('$home/Desktop/RansomwareQuarantine');
    
    try {
      if (!await quarantineDir.exists()) {
        await quarantineDir.create(recursive: true);
      }

      int quarantined = 0;
      final List<int> toRemove = [];

      for (var index in _selectedIndices) {
        if (index < _scanResults.length) {
          final result = _scanResults[index];
          try {
            final file = File(result.filePath);
            
            if (!await file.exists()) {
              continue;
            }
            
            final fileName = result.fileName;
            var destination = File('${quarantineDir.path}/$fileName');
            
            int counter = 1;
            while (await destination.exists()) {
              final nameParts = fileName.split('.');
              if (nameParts.length > 1) {
                final name = nameParts.sublist(0, nameParts.length - 1).join('.');
                final ext = nameParts.last;
                destination = File('${quarantineDir.path}/${name}_$counter.$ext');
              } else {
                destination = File('${quarantineDir.path}/${fileName}_$counter');
              }
              counter++;
            }
            
            await file.copy(destination.path);
            await file.delete();
            
            quarantined++;
            toRemove.add(index);
            
          } catch (e) {
            print('❌ Error: $e');
          }
        }
      }

      setState(() {
        toRemove.sort((a, b) => b.compareTo(a));
        for (var index in toRemove) {
          _scanResults.removeAt(index);
        }
        _selectedIndices.clear();
        _detectedThreats = _scanResults.length;
      });

      if (quarantined > 0) {
        MessageService().addQuarantineSuccess(
          quarantined,
          quarantineDir.path,
        );
        _showMessage('✅ $quarantined file(s) quarantined to Documents/RansomwareQuarantine', Colors.green);
      }
      
    } catch (e) {
      print('❌ Critical error: $e');
      _showMessage('❌ Error: $e', Colors.red);
    }
  }

  Future<void> _deleteSelected() async {
    if (_selectedIndices.isEmpty) {
      _showMessage('Please select files to delete', Colors.orange);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.warning_rounded, color: Colors.red),
            const SizedBox(width: 12),
            const Text('Confirm Deletion'),
          ],
        ),
        content: Text('Are you sure you want to permanently delete ${_selectedIndices.length} file(s)?\n\nThis action cannot be undone!'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    int deleted = 0;
    final List<int> toRemove = [];
    final String scanPath = _pathController.text;

    for (var index in _selectedIndices) {
      if (index < _scanResults.length) {
        final result = _scanResults[index];
        try {
          final file = File(result.filePath);
          if (await file.exists()) {
            await file.delete();
            deleted++;
            toRemove.add(index);
          }
        } catch (e) {
          print('Error deleting ${result.fileName}: $e');
        }
      }
    }

    setState(() {
      toRemove.sort((a, b) => b.compareTo(a));
      for (var index in toRemove) {
        _scanResults.removeAt(index);
      }
      _selectedIndices.clear();
      _detectedThreats = _scanResults.length;
    });

    if (deleted > 0) {
      MessageService().addDeletionSuccess(deleted, scanPath);
      _showMessage('🗑️ $deleted file(s) deleted permanently', Colors.red);
    }
  }

  void _showMessage(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.info_rounded, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: color,
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    final seconds = duration.inSeconds % 60;
    
    if (hours > 0) {
      return '${hours}h ${minutes}m ${seconds}s';
    } else if (minutes > 0) {
      return '${minutes}m ${seconds}s';
    } else {
      return '${seconds}s';
    }
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
    return '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(1)} GB';
  }

  @override
  Widget build(BuildContext context) {
    final progress = _totalFiles > 0 ? _scannedFiles / _totalFiles : 0.0;
    
    return Column(
      children: [
        _buildHeader(context),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 1, child: _buildProgressSection(progress)),
                    const SizedBox(width: 20),
                    Expanded(flex: 1, child: _buildStatisticsSection()),
                  ],
                ),
                const SizedBox(height: 24),
                _buildDetectedFilesTable(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context) {
  // Get current model directly (won't auto-update, but works)
  final currentModel = ModelState.selectedModel;
  
  String currentModelName = currentModel == MLModel.randomForest 
      ? 'Random Forest Classifier'
      : 'Logistic Regression';
  
  Color modelColor = currentModel == MLModel.randomForest
      ? const Color(0xFF10B981)
      : const Color(0xFF6366F1);
  
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white,
          const Color(0xFF6366F1).withOpacity(0.02),
        ],
      ),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF6366F1).withOpacity(0.08),
          blurRadius: 20,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF6366F1).withOpacity(0.3),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: const Icon(Icons.security_rounded, color: Colors.white, size: 32),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Security Scanner',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E1E2E),
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          modelColor.withOpacity(0.15),
                          modelColor.withOpacity(0.05),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: modelColor.withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: modelColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'ML-Powered Detection',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: modelColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    currentModelName,
                    style: TextStyle(
                      fontSize: 13, 
                      color: Colors.grey[600], 
                      fontWeight: FontWeight.w500
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (currentModel == MLModel.logisticRegression)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF6366F1).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF6366F1).withOpacity(0.3)),
                      ),
                      child: const Text(
                        'Entropy',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF6366F1),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}


  Widget _buildProgressSection(double progress) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white,
            const Color(0xFF6366F1).withOpacity(0.03),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFF6366F1).withOpacity(0.15),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6366F1).withOpacity(0.1),
            spreadRadius: 0,
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              if (_isScanning)
                ScaleTransition(
                  scale: _pulseAnimation,
                  child: Container(
                    width: 230,
                    height: 230,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFF6366F1).withOpacity(0.3),
                          const Color(0xFF6366F1).withOpacity(0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              CircularPercentIndicator(
                radius: 110.0,
                lineWidth: 16.0,
                percent: progress.clamp(0.0, 1.0),
                center: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_isScanning)
                      RotationTransition(
                        turns: _scanningAnimation,
                        child: Icon(
                          Icons.shield_rounded,
                          size: 48,
                          color: const Color(0xFF6366F1).withOpacity(0.3),
                        ),
                      ),
                    const SizedBox(height: 8),
                    ShaderMask(
                      shaderCallback: (bounds) => const LinearGradient(
                        colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                      ).createShader(bounds),
                      child: Text(
                        '${(progress * 100).toStringAsFixed(0)}%',
                        style: const TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    if (_isScanning)
                      Text(
                        'Scanning...',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                  ],
                ),
                progressColor: const Color(0xFF6366F1),
                backgroundColor: const Color(0xFFF1F5F9),
                circularStrokeCap: CircularStrokeCap.round,
                animateFromLastPercent: true,
                animation: true,
                animationDuration: 500,
              ),
            ],
          ),
          const SizedBox(height: 36),
          
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF7F8FC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF6366F1).withOpacity(0.1)),
            ),
            child: TextField(
              controller: _pathController,
              decoration: InputDecoration(
                hintText: 'Select directory to scan',
                hintStyle: TextStyle(color: Colors.grey[400]),
                prefixIcon: Icon(Icons.folder_rounded, color: const Color(0xFF6366F1).withOpacity(0.6)),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.all(20),
              ),
              readOnly: true,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(height: 16),
          
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _pickDirectory,
              icon: const Icon(Icons.folder_open_rounded, size: 20),
              label: const Text('Browse Folder', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF7F8FC),
                foregroundColor: const Color(0xFF6366F1),
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
            ),
          ),
          const SizedBox(height: 12),
          
          Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: _isScanning
                        ? null
                        : const LinearGradient(
                            colors: [Color(0xFF10B981), Color(0xFF059669)],
                          ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: _isScanning
                        ? []
                        : [
                            BoxShadow(
                              color: const Color(0xFF10B981).withOpacity(0.3),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ],
                  ),
                  child: ElevatedButton.icon(
                    onPressed: _isScanning ? null : _startScan,
                    icon: const Icon(Icons.play_arrow_rounded, size: 22),
                    label: const Text('Start Scan', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isScanning ? Colors.grey[300] : Colors.transparent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                      shadowColor: Colors.transparent,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: _isScanning
                        ? const LinearGradient(
                            colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
                          )
                        : null,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: _isScanning
                        ? [
                            BoxShadow(
                              color: const Color(0xFFEF4444).withOpacity(0.3),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ]
                        : [],
                  ),
                  child: ElevatedButton.icon(
                    onPressed: _isScanning ? _stopScan : null,
                    icon: const Icon(Icons.stop_rounded, size: 22),
                    label: const Text('Stop', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isScanning ? Colors.transparent : Colors.grey[300],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                      shadowColor: Colors.transparent,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatisticsSection() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF6366F1).withOpacity(0.4),
                spreadRadius: 0,
                blurRadius: 30,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.analytics_rounded, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Scan Statistics',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              _buildStatRowWhite('Scanned items', '$_scannedFiles', Icons.check_circle_outline_rounded),
              const SizedBox(height: 18),
              _buildStatRowWhite('Total items', '$_totalFiles', Icons.folder_rounded),
              const SizedBox(height: 18),
              _buildStatRowWhite('Detected threats', '$_detectedThreats', Icons.warning_rounded),
              const SizedBox(height: 18),
              _buildStatRowWhite('Scanned bytes', _formatBytes(_bytesProcessed), Icons.storage_rounded),
              const SizedBox(height: 18),
              _buildStatRowWhite('Time elapsed', _elapsedTime, Icons.timer_rounded),
            ],
          ),
        ),
        const SizedBox(height: 20),
        
        Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF59E0B).withOpacity(0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ElevatedButton.icon(
                  onPressed: _quarantineSelected,
                  icon: const Icon(Icons.shield_rounded, size: 20),
                  label: Text('Quarantine (${_selectedIndices.length})', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                    shadowColor: Colors.transparent,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFEF4444).withOpacity(0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ElevatedButton.icon(
                  onPressed: _deleteSelected,
                  icon: const Icon(Icons.delete_forever_rounded, size: 20),
                  label: Text('Delete (${_selectedIndices.length})', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                    shadowColor: Colors.transparent,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatRowWhite(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.8)),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetectedFilesTable() {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFEF4444).withOpacity(0.15), width: 2),
        boxShadow: [
          BoxShadow(
            color: _detectedThreats > 0 
                ? const Color(0xFFEF4444).withOpacity(0.12)
                : Colors.black.withOpacity(0.04),
            spreadRadius: 0,
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFFEF4444).withOpacity(0.15),
                          const Color(0xFFEF4444).withOpacity(0.05),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.bug_report_rounded, color: Color(0xFFEF4444), size: 24),
                  ),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Detected Threats',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF1E1E2E)),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$_detectedThreats threats found • ${_selectedIndices.length} selected',
                        style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                children: [
                  if (_scanResults.isNotEmpty)
                    TextButton.icon(
                      onPressed: _selectAll,
                      icon: Icon(
                        _selectedIndices.length == _scanResults.length 
                            ? Icons.check_box_rounded 
                            : Icons.check_box_outline_blank_rounded,
                        size: 20,
                      ),
                      label: const Text('Select All'),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF6366F1),
                      ),
                    ),
                  if (_detectedThreats > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFEF4444).withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.warning_rounded, color: Colors.white, size: 16),
                          SizedBox(width: 6),
                          Text(
                            'CRITICAL',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),
          _scanResults.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(60.0),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                const Color(0xFF10B981).withOpacity(0.15),
                                const Color(0xFF10B981).withOpacity(0.05),
                              ],
                            ),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.verified_user_rounded, size: 64, color: Color(0xFF10B981)),
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'No threats detected',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E1E2E)),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Your system is secure',
                          style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                        ),
                      ],
                    ),
                  ),
                )
              : SizedBox(
                  height: 350,
                  child: ListView.builder(
                    itemCount: _scanResults.length,
                    itemBuilder: (context, index) {
                      final result = _scanResults[index];
                      final isSelected = _selectedIndices.contains(index);
                      return _buildThreatCard(result, index, isSelected);
                    },
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildThreatCard(ScanResult result, int index, bool isSelected) {
    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: 300 + (index * 50)),
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 20 * (1 - value)),
          child: Opacity(
            opacity: value,
            child: InkWell(
              onTap: () => _toggleSelection(index),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      isSelected 
                          ? const Color(0xFF6366F1).withOpacity(0.08)
                          : Colors.white,
                      isSelected 
                          ? const Color(0xFF8B5CF6).withOpacity(0.05)
                          : const Color(0xFFEF4444).withOpacity(0.03),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected 
                        ? const Color(0xFF6366F1).withOpacity(0.5)
                        : const Color(0xFFEF4444).withOpacity(0.3), 
                    width: isSelected ? 3 : 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isSelected 
                          ? const Color(0xFF6366F1).withOpacity(0.2)
                          : const Color(0xFFEF4444).withOpacity(0.1),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        gradient: isSelected 
                            ? const LinearGradient(
                                colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                              )
                            : null,
                        color: isSelected ? null : Colors.grey[200],
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: isSelected ? Colors.transparent : Colors.grey[400]!,
                          width: 2,
                        ),
                      ),
                      child: isSelected 
                          ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
                          : null,
                    ),
                    const SizedBox(width: 16),
                    
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFEF4444).withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.dangerous_rounded, color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 16),
                    
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            result.fileName,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E1E2E),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            result.filePath,
                            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEF4444).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  result.reason,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFFEF4444),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.grey[200],
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Entropy: ${result.entropy.toStringAsFixed(2)}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey[700],
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            result.confidencePercent,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          result.fileSizeFormatted,
                          style: TextStyle(fontSize: 12, color: Colors.grey[500], fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
