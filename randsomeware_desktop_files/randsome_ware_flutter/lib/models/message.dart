import 'package:flutter/material.dart';

class Message {
  final String title;
  final String content;
  final String time;
  bool isRead;
  final IconData icon;
  final Color color;

  Message(
    this.title,
    this.content,
    this.time,
    this.isRead,
    this.icon,
    this.color,
  );
}
