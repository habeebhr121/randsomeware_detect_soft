import 'dart:async';
import 'dart:io';

class SystemMonitorService {
  Timer? _monitorTimer;
  
  // Keep last known values
  double _lastCpu = 0.0;
  double _lastMemory = 0.0;
  double _lastDisk = 0.0;
  double _lastNetworkRx = 0.0;
  double _lastNetworkTx = 0.0;
  
  // For CPU calculation
  int _previousIdleTicks = 0;
  int _previousTotalTicks = 0;
  
  Future<Map<String, double>> getSystemMetrics() async {
    final Map<String, double> metrics = {};

    if (Platform.isMacOS) {
      // CPU Usage
      metrics['cpu'] = await _getMacOSCPU();
      
      // Memory Usage
      metrics['memory'] = await _getMacOSMemory();
      
      // Disk Usage
      metrics['disk'] = await _getMacOSDisk();
      
      // Network Speed
      final networkSpeed = await _getMacOSNetworkSpeed();
      metrics['networkRx'] = networkSpeed['download'] ?? 0.0;
      metrics['networkTx'] = networkSpeed['upload'] ?? 0.0;
      
    } else if (Platform.isWindows) {
      metrics['cpu'] = await _getWindowsCPU();
      metrics['memory'] = await _getWindowsMemory();
      metrics['disk'] = await _getWindowsDisk();
      metrics['networkRx'] = 0.0;
      metrics['networkTx'] = 0.0;
    } else {
      // Linux or other
      metrics['cpu'] = await _getLinuxCPU();
      metrics['memory'] = await _getLinuxMemory();
      metrics['disk'] = await _getLinuxDisk();
      metrics['networkRx'] = 0.0;
      metrics['networkTx'] = 0.0;
    }

    // Derived metrics
    metrics['temperature'] = 40 + (metrics['cpu']! * 0.5);
    metrics['gpu'] = metrics['cpu']! * 0.6;

    return metrics;
  }

  // ========== macOS CPU ==========
  Future<double> _getMacOSCPU() async {
    try {
      final result = await Process.run('sh', [
        '-c',
        'top -l 1 | grep "CPU usage"'
      ]).timeout(const Duration(seconds: 3));
      
      if (result.exitCode == 0) {
        final output = result.stdout.toString();
        
        // Parse: "CPU usage: 5.48% user, 10.23% sys, 84.28% idle"
        final userMatch = RegExp(r'(\d+\.?\d*)\s*%\s*user').firstMatch(output);
        final sysMatch = RegExp(r'(\d+\.?\d*)\s*%\s*sys').firstMatch(output);
        
        if (userMatch != null && sysMatch != null) {
          final user = double.tryParse(userMatch.group(1) ?? '0') ?? 0.0;
          final sys = double.tryParse(sysMatch.group(1) ?? '0') ?? 0.0;
          _lastCpu = (user + sys).clamp(0, 100);
          
          // print('✅ CPU: ${_lastCpu.toStringAsFixed(2)}% (user: $user%, sys: $sys%)');
          return _lastCpu;
        }
      }
    } catch (e) {
      print('❌ CPU Error: $e');
    }
    
    return _lastCpu;
  }

  // ========== macOS Memory ==========
  Future<double> _getMacOSMemory() async {
    try {
      final result = await Process.run('vm_stat', []).timeout(const Duration(seconds: 3));
      
      if (result.exitCode == 0) {
        final output = result.stdout.toString();
        
        int pageSize = 4096;
        int pagesActive = 0;
        int pagesWired = 0;
        int pagesFree = 0;
        int pagesInactive = 0;
        int pagesSpeculative = 0;
        
        for (var line in output.split('\n')) {
          if (line.isEmpty) continue;
          
          if (line.contains('page size of')) {
            final match = RegExp(r'(\d+)').firstMatch(line);
            if (match != null) {
              pageSize = int.tryParse(match.group(1) ?? '4096') ?? 4096;
            }
          } else if (line.contains('Pages active:')) {
            final match = RegExp(r':[\s]*(\d+)').firstMatch(line);
            if (match != null) pagesActive = int.tryParse(match.group(1) ?? '0') ?? 0;
          } else if (line.contains('Pages wired down:')) {
            final match = RegExp(r':[\s]*(\d+)').firstMatch(line);
            if (match != null) pagesWired = int.tryParse(match.group(1) ?? '0') ?? 0;
          } else if (line.contains('Pages free:')) {
            final match = RegExp(r':[\s]*(\d+)').firstMatch(line);
            if (match != null) pagesFree = int.tryParse(match.group(1) ?? '0') ?? 0;
          } else if (line.contains('Pages inactive:')) {
            final match = RegExp(r':[\s]*(\d+)').firstMatch(line);
            if (match != null) pagesInactive = int.tryParse(match.group(1) ?? '0') ?? 0;
          } else if (line.contains('Pages speculative:')) {
            final match = RegExp(r':[\s]*(\d+)').firstMatch(line);
            if (match != null) pagesSpeculative = int.tryParse(match.group(1) ?? '0') ?? 0;
          }
        }
        
        final usedPages = pagesActive + pagesWired;
        final totalPages = usedPages + pagesFree + pagesInactive + pagesSpeculative;
        
        if (totalPages > 0) {
          _lastMemory = ((usedPages / totalPages) * 100).clamp(0, 100);
          
          final usedGB = (usedPages * pageSize) / 1024 / 1024 / 1024;
          final totalGB = (totalPages * pageSize) / 1024 / 1024 / 1024;
          
          // print('✅ Memory: ${usedGB.toStringAsFixed(2)}GB / ${totalGB.toStringAsFixed(2)}GB (${_lastMemory.toStringAsFixed(2)}%)');
          return _lastMemory;
        }
      }
    } catch (e) {
      print('❌ Memory Error: $e');
    }
    
    return _lastMemory;
  }

  // ========== macOS Disk ==========
  Future<double> _getMacOSDisk() async {
    try {
      final result = await Process.run('df', ['-h', '/']).timeout(const Duration(seconds: 3));
      
      if (result.exitCode == 0) {
        final lines = result.stdout.toString().split('\n');
        if (lines.length > 1) {
          final parts = lines[1].split(RegExp(r'\s+'));
          if (parts.length >= 5) {
            final capacityStr = parts[4].replaceAll('%', '');
            _lastDisk = double.tryParse(capacityStr) ?? _lastDisk;
            
            // print('✅ Disk: ${parts[2]} used / ${parts[1]} total (${_lastDisk.toStringAsFixed(2)}%)');
            return _lastDisk;
          }
        }
      }
    } catch (e) {
      print('❌ Disk Error: $e');
    }
    
    return _lastDisk;
  }

  // ========== macOS Network Speed ==========
  Future<Map<String, double>> _getMacOSNetworkSpeed() async {
    try {
      final result = await Process.run('netstat', ['-ib']).timeout(const Duration(seconds: 3));
      
      if (result.exitCode == 0) {
        final lines = result.stdout.toString().split('\n');
        
        for (var line in lines) {
          // Look for en0 (main network interface)
          if (line.contains('en0') && !line.contains('Link')) {
            final parts = line.split(RegExp(r'\s+'));
            if (parts.length > 9) {
              final rxBytes = double.tryParse(parts[6]) ?? 0.0;
              final txBytes = double.tryParse(parts[9]) ?? 0.0;
              
              // Convert to Mbps (approximation)
              _lastNetworkRx = (rxBytes / 1024 / 1024 / 8); // MB/s to Mbps
              _lastNetworkTx = (txBytes / 1024 / 1024 / 8);
              
              // print('✅ Network: Download=${_lastNetworkRx.toStringAsFixed(2)} Mbps, Upload=${_lastNetworkTx.toStringAsFixed(2)} Mbps');
              
              return {
                'download': _lastNetworkRx,
                'upload': _lastNetworkTx,
              };
            }
          }
        }
      }
    } catch (e) {
      // print('❌ Network Error: $e');
    }
    
    return {
      'download': _lastNetworkRx,
      'upload': _lastNetworkTx,
    };
  }

  // ========== Windows CPU ==========
  Future<double> _getWindowsCPU() async {
    try {
      final result = await Process.run('wmic', ['cpu', 'get', 'loadpercentage']).timeout(const Duration(seconds: 3));
      
      if (result.exitCode == 0) {
        final lines = result.stdout.toString().split('\n');
        if (lines.length > 1) {
          _lastCpu = double.tryParse(lines[1].trim()) ?? _lastCpu;
          // print('✅ CPU: ${_lastCpu.toStringAsFixed(2)}%');
          return _lastCpu;
        }
      }
    } catch (e) {
      print('❌ Windows CPU Error: $e');
    }
    return _lastCpu;
  }

  // ========== Windows Memory ==========
  Future<double> _getWindowsMemory() async {
    try {
      final result = await Process.run('wmic', ['OS', 'get', 'FreePhysicalMemory,TotalVisibleMemorySize']).timeout(const Duration(seconds: 3));
      
      if (result.exitCode == 0) {
        final lines = result.stdout.toString().split('\n');
        if (lines.length > 1) {
          final parts = lines[1].trim().split(RegExp(r'\s+'));
          if (parts.length >= 2) {
            final free = double.tryParse(parts[0]) ?? 0.0;
            final total = double.tryParse(parts[1]) ?? 1.0;
            _lastMemory = ((total - free) / total * 100).clamp(0, 100);
            // print('✅ Memory: ${_lastMemory.toStringAsFixed(2)}%');
            return _lastMemory;
          }
        }
      }
    } catch (e) {
      print('❌ Windows Memory Error: $e');
    }
    return _lastMemory;
  }

  // ========== Windows Disk ==========
  Future<double> _getWindowsDisk() async {
    try {
      final result = await Process.run('wmic', ['logicaldisk', 'where', 'DeviceID="C:"', 'get', 'Size,FreeSpace']).timeout(const Duration(seconds: 3));
      
      if (result.exitCode == 0) {
        final lines = result.stdout.toString().split('\n');
        if (lines.length > 1) {
          final parts = lines[1].trim().split(RegExp(r'\s+'));
          if (parts.length >= 2) {
            final free = double.tryParse(parts[0]) ?? 0.0;
            final total = double.tryParse(parts[1]) ?? 1.0;
            if (total > 0) {
              _lastDisk = ((total - free) / total * 100).clamp(0, 100);
              // print('✅ Disk: ${_lastDisk.toStringAsFixed(2)}%');
              return _lastDisk;
            }
          }
        }
      }
    } catch (e) {
      print('❌ Windows Disk Error: $e');
    }
    return _lastDisk;
  }

  // ========== Linux CPU ==========
  Future<double> _getLinuxCPU() async {
    try {
      final result = await Process.run('sh', [
        '-c',
        'top -bn1 | grep "Cpu(s)"'
      ]).timeout(const Duration(seconds: 3));
      
      if (result.exitCode == 0) {
        final output = result.stdout.toString();
        final idleMatch = RegExp(r'(\d+\.?\d*)\s*%?\s*id').firstMatch(output);
        
        if (idleMatch != null) {
          final idle = double.tryParse(idleMatch.group(1) ?? '0') ?? 0.0;
          _lastCpu = (100 - idle).clamp(0, 100);
          // print('✅ CPU: ${_lastCpu.toStringAsFixed(2)}%');
          return _lastCpu;
        }
      }
    } catch (e) {
      print('❌ Linux CPU Error: $e');
    }
    return _lastCpu;
  }

  // ========== Linux Memory ==========
  Future<double> _getLinuxMemory() async {
    try {
      final result = await Process.run('free', ['-m']).timeout(const Duration(seconds: 3));
      
      if (result.exitCode == 0) {
        final lines = result.stdout.toString().split('\n');
        if (lines.length > 1) {
          final parts = lines[1].split(RegExp(r'\s+'));
          if (parts.length > 2) {
            final total = double.tryParse(parts[1]) ?? 1.0;
            final used = double.tryParse(parts[2]) ?? 0.0;
            _lastMemory = ((used / total) * 100).clamp(0, 100);
            // print('✅ Memory: ${_lastMemory.toStringAsFixed(2)}%');
            return _lastMemory;
          }
        }
      }
    } catch (e) {
      print('❌ Linux Memory Error: $e');
    }
    return _lastMemory;
  }

  // ========== Linux Disk ==========
  Future<double> _getLinuxDisk() async {
    try {
      final result = await Process.run('df', ['-h', '/']).timeout(const Duration(seconds: 3));
      
      if (result.exitCode == 0) {
        final lines = result.stdout.toString().split('\n');
        if (lines.length > 1) {
          final match = RegExp(r'(\d+)%').firstMatch(lines[1]);
          if (match != null) {
            _lastDisk = double.tryParse(match.group(1) ?? '0') ?? _lastDisk;
            // print('✅ Disk: ${_lastDisk.toStringAsFixed(2)}%');
            return _lastDisk;
          }
        }
      }
    } catch (e) {
      print('❌ Linux Disk Error: $e');
    }
    return _lastDisk;
  }

  void dispose() {
    _monitorTimer?.cancel();
  }
}
