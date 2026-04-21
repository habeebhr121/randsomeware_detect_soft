import 'package:flutter/material.dart';

class Customer {
  final String name;
  final String email;
  final String plan;
  final String status;
  final Color statusColor;

  Customer(
    this.name,
    this.email,
    this.plan,
    this.status,
    this.statusColor,
  );
}
