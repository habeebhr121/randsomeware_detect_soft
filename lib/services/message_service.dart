import 'package:flutter/material.dart';

class SecurityMessage {
  final String title;
  final String content;
  final String location;
  final DateTime timestamp;
  final MessageType type;
  final IconData icon;
  final Color color;

  SecurityMessage({
    required this.title,
    required this.content,
    required this.location,
    required this.timestamp,
    required this.type,
    required this.icon,
    required this.color,
  });

  String get timeAgo {
    final now = DateTime.now();
    final difference = now.difference(timestamp);
    
    if (difference.inSeconds < 60) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return '${(difference.inDays / 7).floor()}w ago';
    }
  }
}

enum MessageType {
  threat,
  scan,
  quarantine,
  deletion,
  linkScan,
  success,
  warning,
}

class MessageService {
  static final MessageService _instance = MessageService._internal();
  factory MessageService() => _instance;
  MessageService._internal();

  final List<SecurityMessage> _messages = [];
  final List<Function> _listeners = [];

  List<SecurityMessage> get messages => List.unmodifiable(_messages);

  void addListener(Function listener) {
    _listeners.add(listener);
  }

  void removeListener(Function listener) {
    _listeners.remove(listener);
  }

  void _notifyListeners() {
    for (var listener in _listeners) {
      listener();
    }
  }

  void addMessage(SecurityMessage message) {
    _messages.insert(0, message);
    _notifyListeners();
    print('📨 Message added: ${message.title}');
  }

  void addThreatDetected(String filename, String location, int threatCount) {
    addMessage(SecurityMessage(
      title: '🚨 Threat Detected',
      content: 'Found $threatCount malicious file${threatCount > 1 ? 's' : ''} in scan',
      location: location,
      timestamp: DateTime.now(),
      type: MessageType.threat,
      icon: Icons.dangerous_rounded,
      color: const Color(0xFFEF4444),
    ));
  }

  void addScanComplete(String location, int scanned, int threats) {
    addMessage(SecurityMessage(
      title: threats > 0 ? '⚠️ Scan Complete - Threats Found' : '✅ Scan Complete - All Clear',
      content: 'Scanned $scanned files, detected $threats threat${threats != 1 ? 's' : ''}',
      location: location,
      timestamp: DateTime.now(),
      type: threats > 0 ? MessageType.warning : MessageType.success,
      icon: threats > 0 ? Icons.warning_rounded : Icons.check_circle_rounded,
      color: threats > 0 ? const Color(0xFFF59E0B) : const Color(0xFF10B981),
    ));
  }

  void addQuarantineSuccess(int count, String location) {
    addMessage(SecurityMessage(
      title: '🛡️ Files Quarantined',
      content: 'Successfully quarantined $count file${count > 1 ? 's' : ''}',
      location: location,
      timestamp: DateTime.now(),
      type: MessageType.quarantine,
      icon: Icons.shield_rounded,
      color: const Color(0xFFF59E0B),
    ));
  }

  void addDeletionSuccess(int count, String location) {
    addMessage(SecurityMessage(
      title: '🗑️ Files Deleted',
      content: 'Permanently deleted $count malicious file${count > 1 ? 's' : ''}',
      location: location,
      timestamp: DateTime.now(),
      type: MessageType.deletion,
      icon: Icons.delete_forever_rounded,
      color: const Color(0xFFEF4444),
    ));
  }

  void addLinkScanResult(String domain, bool isSafe, int threatScore) {
    addMessage(SecurityMessage(
      title: isSafe ? '✅ Link Safe' : '⚠️ Malicious Link Detected',
      content: isSafe 
          ? 'URL verified as safe to visit'
          : 'Threat score: $threatScore/100 - Do not visit',
      location: domain,
      timestamp: DateTime.now(),
      type: isSafe ? MessageType.success : MessageType.threat,
      icon: isSafe ? Icons.check_circle_rounded : Icons.dangerous_rounded,
      color: isSafe ? const Color(0xFF10B981) : const Color(0xFFEF4444),
    ));
  }

  void clearMessages() {
    _messages.clear();
    _notifyListeners();
  }

  int get unreadCount => _messages.length;
}
