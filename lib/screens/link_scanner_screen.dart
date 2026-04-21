import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import '../services/message_service.dart';


class LinkScannerScreen extends StatefulWidget {
  const LinkScannerScreen({super.key});

  @override
  State<LinkScannerScreen> createState() => _LinkScannerScreenState();
}

class _LinkScannerScreenState extends State<LinkScannerScreen> with TickerProviderStateMixin {
  final TextEditingController _urlController = TextEditingController();
  final List<LinkScanResult> _scanHistory = [];
  
  bool _isScanning = false;
  LinkScanResult? _currentResult;
  
  late AnimationController _scanAnimationController;
  late AnimationController _resultAnimationController;
  late Animation<double> _rotationAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    
    _scanAnimationController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    
    _resultAnimationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    
    _rotationAnimation = Tween<double>(begin: 0, end: 1).animate(_scanAnimationController);
    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _resultAnimationController, curve: Curves.elasticOut),
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    _scanAnimationController.dispose();
    _resultAnimationController.dispose();
    super.dispose();
  }

  Future<void> _scanUrl() async {
  final url = _urlController.text.trim();
  
  if (url.isEmpty) {
    _showMessage('Please enter a URL to scan', Colors.orange);
    return;
  }

  if (!_isValidUrl(url)) {
    _showMessage('Please enter a valid URL', Colors.red);
    return;
  }

  setState(() {
    _isScanning = true;
    _currentResult = null;
  });

  _scanAnimationController.repeat();

  // Simulate scanning delay
  await Future.delayed(const Duration(seconds: 2));

  // Perform malicious link check
  final result = _checkMaliciousUrl(url);

  setState(() {
    _isScanning = false;
    _currentResult = result;
    _scanHistory.insert(0, result);
    if (_scanHistory.length > 10) {
      _scanHistory.removeLast();
    }
    
    // ← ADD THIS MESSAGE NOTIFICATION
    MessageService().addLinkScanResult(
      result.domain,
      result.safety == SafetyLevel.safe,
      result.threatScore,
    );
  });

  _scanAnimationController.stop();
  _resultAnimationController.forward(from: 0);
}


  bool _isValidUrl(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.hasScheme && (uri.scheme == 'http' || uri.scheme == 'https');
    } catch (e) {
      return false;
    }
  }

  LinkScanResult _checkMaliciousUrl(String url) {
    final uri = Uri.parse(url);
    final domain = uri.host.toLowerCase();
    
    // Malicious indicators
    final suspiciousTLDs = ['.tk', '.ml', '.ga', '.cf', '.gq', '.xyz', '.top', '.work'];
    final suspiciousKeywords = ['phishing', 'hack', 'malware', 'virus', 'crack', 'keygen', 'warez'];
    final shorteners = ['bit.ly', 'tinyurl', 'goo.gl', 't.co', 'ow.ly', 't.ly'];
    
    int threatScore = 0;
    List<String> reasons = [];
    
    // Check suspicious TLDs
    for (var tld in suspiciousTLDs) {
      if (domain.endsWith(tld)) {
        threatScore += 30;
        reasons.add('Suspicious TLD: $tld');
        break;
      }
    }
    
    // Check suspicious keywords
    for (var keyword in suspiciousKeywords) {
      if (url.toLowerCase().contains(keyword)) {
        threatScore += 25;
        reasons.add('Suspicious keyword: $keyword');
      }
    }
    
    // Check URL shorteners
    for (var shortener in shorteners) {
      if (domain.contains(shortener)) {
        threatScore += 15;
        reasons.add('URL shortener detected');
        break;
      }
    }
    
    // Check IP address instead of domain
    if (RegExp(r'^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$').hasMatch(domain)) {
      threatScore += 20;
      reasons.add('IP address instead of domain');
    }
    
    // Check excessive subdomain levels
    if (domain.split('.').length > 4) {
      threatScore += 15;
      reasons.add('Multiple subdomains');
    }
    
    // Check for HTTPS
    if (uri.scheme == 'http') {
      threatScore += 10;
      reasons.add('No HTTPS encryption');
    }
    
    // Check for @ symbol (credential phishing)
    if (url.contains('@')) {
      threatScore += 35;
      reasons.add('Potential credential phishing');
    }
    
    // Determine safety level
    SafetyLevel safety;
    if (threatScore >= 50) {
      safety = SafetyLevel.dangerous;
    } else if (threatScore >= 25) {
      safety = SafetyLevel.suspicious;
    } else {
      safety = SafetyLevel.safe;
    }
    
    if (reasons.isEmpty) {
      reasons.add('No malicious indicators found');
    }
    
    return LinkScanResult(
      url: url,
      domain: domain,
      safety: safety,
      threatScore: threatScore,
      reasons: reasons,
      timestamp: DateTime.now(),
    );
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

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildHeader(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 1, child: _buildScannerSection()),
                    const SizedBox(width: 20),
                    Expanded(flex: 1, child: _buildResultSection()),
                  ],
                ),
                const SizedBox(height: 24),
                _buildHistorySection(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white,
            const Color(0xFFEC4899).withOpacity(0.02),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFEC4899).withOpacity(0.08),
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
                colors: [Color(0xFFEC4899), Color(0xFFF43F5E)],
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFEC4899).withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const Icon(Icons.link_rounded, color: Colors.white, size: 32),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Link Scanner',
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
                            const Color(0xFFEC4899).withOpacity(0.15),
                            const Color(0xFFF43F5E).withOpacity(0.05),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFEC4899).withOpacity(0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Color(0xFFEC4899),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'Real-time Protection',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFEC4899),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Check URLs for malicious content',
                      style: TextStyle(fontSize: 13, color: Colors.grey[600], fontWeight: FontWeight.w500),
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

  Widget _buildScannerSection() {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white,
            const Color(0xFFEC4899).withOpacity(0.03),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFFEC4899).withOpacity(0.15),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFEC4899).withOpacity(0.1),
            spreadRadius: 0,
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          // Scanning Animation
          if (_isScanning)
            RotationTransition(
              turns: _rotationAnimation,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFEC4899).withOpacity(0.3),
                      const Color(0xFFEC4899).withOpacity(0.0),
                    ],
                  ),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFEC4899), Color(0xFFF43F5E)],
                      ),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFEC4899).withOpacity(0.5),
                          blurRadius: 20,
                          spreadRadius: 5,
                        ),
                      ],
                    ),
                    child: const Icon(Icons.search_rounded, color: Colors.white, size: 40),
                  ),
                ),
              ),
            )
          else
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFFEC4899).withOpacity(0.1),
                    const Color(0xFFF43F5E).withOpacity(0.05),
                  ],
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.link_rounded, color: Color(0xFFEC4899), size: 60),
            ),
          
          const SizedBox(height: 32),
          
          // URL Input
          TextField(
            controller: _urlController,
            decoration: InputDecoration(
              hintText: 'Enter URL to scan (e.g., https://example.com)',
              hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
              prefixIcon: Icon(Icons.language_rounded, color: const Color(0xFFEC4899).withOpacity(0.6)),
              suffixIcon: _urlController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () => setState(() => _urlController.clear()),
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: const Color(0xFFEC4899).withOpacity(0.2)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: const Color(0xFFEC4899).withOpacity(0.2)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: Color(0xFFEC4899), width: 2),
              ),
              filled: true,
              fillColor: const Color(0xFFF7F8FC),
              contentPadding: const EdgeInsets.all(20),
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _scanUrl(),
          ),
          
          const SizedBox(height: 20),
          
          // Scan Button
          SizedBox(
            width: double.infinity,
            child: Container(
              decoration: BoxDecoration(
                gradient: _isScanning
                    ? null
                    : const LinearGradient(
                        colors: [Color(0xFFEC4899), Color(0xFFF43F5E)],
                      ),
                borderRadius: BorderRadius.circular(14),
                boxShadow: _isScanning
                    ? []
                    : [
                        BoxShadow(
                          color: const Color(0xFFEC4899).withOpacity(0.4),
                          blurRadius: 15,
                          offset: const Offset(0, 8),
                        ),
                      ],
              ),
              child: ElevatedButton.icon(
                onPressed: _isScanning ? null : _scanUrl,
                icon: Icon(_isScanning ? Icons.hourglass_empty_rounded : Icons.search_rounded, size: 22),
                label: Text(
                  _isScanning ? 'Scanning...' : 'Scan URL',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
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
          
          const SizedBox(height: 16),
          
          // Quick Actions
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final data = await Clipboard.getData(Clipboard.kTextPlain);
                    if (data?.text != null) {
                      setState(() => _urlController.text = data!.text!);
                    }
                  },
                  icon: const Icon(Icons.content_paste_rounded, size: 18),
                  label: const Text('Paste'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFEC4899),
                    side: BorderSide(color: const Color(0xFFEC4899).withOpacity(0.3)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => setState(() {
                    _urlController.clear();
                    _currentResult = null;
                  }),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Clear'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.grey[700],
                    side: BorderSide(color: Colors.grey[300]!),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildResultSection() {
    if (_currentResult == null && !_isScanning) {
      return _buildEmptyState();
    }
    
    if (_isScanning) {
      return _buildScanningState();
    }
    
    return ScaleTransition(
      scale: _scaleAnimation,
      child: _buildResultCard(_currentResult!),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(60),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(30),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.grey[200]!,
                  Colors.grey[100]!,
                ],
              ),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.link_off_rounded, size: 80, color: Colors.grey[400]),
          ),
          const SizedBox(height: 24),
          Text(
            'No URL Scanned',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.grey[800],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Enter a URL and click scan to check\nfor malicious content',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScanningState() {
    return Container(
      padding: const EdgeInsets.all(60),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFEC4899).withOpacity(0.05),
            const Color(0xFFF43F5E).withOpacity(0.02),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFEC4899).withOpacity(0.2), width: 2),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFEC4899)),
            strokeWidth: 3,
          ),
          const SizedBox(height: 32),
          const Text(
            'Analyzing URL...',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E1E2E),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Checking for malicious indicators',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultCard(LinkScanResult result) {
    Color statusColor;
    IconData statusIcon;
    String statusText;
    
    switch (result.safety) {
      case SafetyLevel.safe:
        statusColor = const Color(0xFF10B981);
        statusIcon = Icons.check_circle_rounded;
        statusText = 'SAFE';
        break;
      case SafetyLevel.suspicious:
        statusColor = const Color(0xFFF59E0B);
        statusIcon = Icons.warning_rounded;
        statusText = 'SUSPICIOUS';
        break;
      case SafetyLevel.dangerous:
        statusColor = const Color(0xFFEF4444);
        statusIcon = Icons.dangerous_rounded;
        statusText = 'DANGEROUS';
        break;
    }

    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white,
            statusColor.withOpacity(0.03),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: statusColor.withOpacity(0.3), width: 2),
        boxShadow: [
          BoxShadow(
            color: statusColor.withOpacity(0.15),
            spreadRadius: 0,
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          // Status Badge
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [statusColor, statusColor.withOpacity(0.8)],
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: statusColor.withOpacity(0.4),
                  blurRadius: 20,
                  spreadRadius: 5,
                ),
              ],
            ),
            child: Icon(statusIcon, color: Colors.white, size: 48),
          ),
          
          const SizedBox(height: 20),
          
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [statusColor, statusColor.withOpacity(0.8)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              statusText,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Domain Info
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.public_rounded, size: 16, color: Colors.grey[600]),
                    const SizedBox(width: 8),
                    Text(
                      'Domain',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  result.domain,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E1E2E),
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Threat Score
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  statusColor.withOpacity(0.1),
                  statusColor.withOpacity(0.05),
                ],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: statusColor.withOpacity(0.3)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Threat Score',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[700],
                      ),
                    ),
                    Text(
                      '${result.threatScore}/100',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: result.threatScore / 100,
                    minHeight: 8,
                    backgroundColor: Colors.grey[200],
                    valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 20),
          
          // Detected Issues
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Detection Details',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.grey[800],
              ),
            ),
          ),
          const SizedBox(height: 12),
          
          ...result.reasons.map((reason) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  result.safety == SafetyLevel.safe 
                      ? Icons.check_circle_rounded 
                      : Icons.error_rounded,
                  size: 18,
                  color: statusColor,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    reason,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[700],
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          )),
        ],
      ),
    );
  }

  Widget _buildHistorySection() {
    if (_scanHistory.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey[200]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            spreadRadius: 0,
            blurRadius: 20,
            offset: const Offset(0, 4),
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
                          const Color(0xFFEC4899).withOpacity(0.15),
                          const Color(0xFFF43F5E).withOpacity(0.1),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.history_rounded, color: Color(0xFFEC4899), size: 24),
                  ),
                  const SizedBox(width: 16),
                  const Text(
                    'Scan History',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E1E2E),
                    ),
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: () => setState(() => _scanHistory.clear()),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Clear All'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.grey[600],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _scanHistory.length,
            itemBuilder: (context, index) {
              final result = _scanHistory[index];
              return _buildHistoryItem(result);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryItem(LinkScanResult result) {
    Color statusColor;
    IconData statusIcon;
    
    switch (result.safety) {
      case SafetyLevel.safe:
        statusColor = const Color(0xFF10B981);
        statusIcon = Icons.check_circle_rounded;
        break;
      case SafetyLevel.suspicious:
        statusColor = const Color(0xFFF59E0B);
        statusIcon = Icons.warning_rounded;
        break;
      case SafetyLevel.dangerous:
        statusColor = const Color(0xFFEF4444);
        statusIcon = Icons.dangerous_rounded;
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: statusColor.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: statusColor.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(statusIcon, color: statusColor, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  result.domain,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E1E2E),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  'Threat Score: ${result.threatScore}/100',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
          ),
          Text(
            _formatTime(result.timestamp),
            style: TextStyle(fontSize: 11, color: Colors.grey[500]),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);
    
    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${difference.inDays}d ago';
    }
  }
}

// Models
enum SafetyLevel {
  safe,
  suspicious,
  dangerous,
}

class LinkScanResult {
  final String url;
  final String domain;
  final SafetyLevel safety;
  final int threatScore;
  final List<String> reasons;
  final DateTime timestamp;

  LinkScanResult({
    required this.url,
    required this.domain,
    required this.safety,
    required this.threatScore,
    required this.reasons,
    required this.timestamp,
  });
}
