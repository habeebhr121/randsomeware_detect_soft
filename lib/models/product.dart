import 'package:flutter/material.dart';

class Product {
  final String name;
  final String description;
  final double price;
  final String status;
  final Color statusColor;
  final IconData icon;

  Product(
    this.name,
    this.description,
    this.price,
    this.status,
    this.statusColor,
    this.icon,
  );
}
