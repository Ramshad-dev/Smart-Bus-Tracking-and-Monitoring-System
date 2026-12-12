import 'dart:convert';
import 'package:flutter/material.dart';

class StudentModel {
  final String studentId;
  final String name;
  final String rollNumber;
  final String className;
  final String photoUrl;
  final String photoBase64;
  final String parentPhoneNumber;
  final String parentEmail;
  final String parentName;
  final String morningStop;
  final String eveningStop;
  final double morningFee;
  final double eveningFee;
  final String busId;
  final String busNo;
  final double totalFee;
  final List<double> embedding;
  final String status;

  StudentModel({
    required this.studentId,
    required this.name,
    required this.rollNumber,
    required this.className,
    required this.photoUrl,
    this.photoBase64 = '',
    this.parentPhoneNumber = '',
    this.parentEmail = '',
    this.parentName = '',
    this.morningStop = '',
    this.eveningStop = '',
    this.morningFee = 0,
    this.eveningFee = 0,
    this.busId = '',
    this.busNo = '',
    this.totalFee = 0,
    required this.embedding,
    this.status = 'active',
  });

  bool get isActive => status.toLowerCase() != 'inactive';

  factory StudentModel.fromMap(String id, Map<String, dynamic> data) {
    final routes = data['routes'];
    final morning = routes is Map ? routes['morning'] : null;
    final evening = routes is Map ? routes['evening'] : null;

    final morningStop =
        morning is Map ? (morning['stop_name']?.toString() ?? '') : '';
    final eveningStop =
        evening is Map ? (evening['stop_name']?.toString() ?? '') : '';

    return StudentModel(
      studentId: id,
      name: data['name'] ?? '',
      rollNumber: data['admission_number']?.toString() ?? data['rollNumber'] ?? '',
      className: data['class'] ?? 'N/A',
      photoUrl: data['photo_path'] ?? data['photoUrl'] ?? '',
      photoBase64: data['photoBase64'] ?? '',
      parentPhoneNumber: data['parent_phone_number']?.toString() ?? '',
      parentEmail: data['parent_email']?.toString() ?? '',
      parentName: _parentName(data),
      morningStop: morningStop,
      eveningStop: eveningStop,
      morningFee: _toDouble(morning is Map ? morning['fee'] : null),
      eveningFee: _toDouble(evening is Map ? evening['fee'] : null),
      busId: data['bus_id']?.toString() ?? '',
      busNo: data['bus_no']?.toString() ?? '',
      totalFee: _toDouble(data['total_fee']),
      embedding: (data['embedding'] as List<dynamic>?)
              ?.map((e) => (e as num).toDouble())
              .toList() ??
          [],
      status: data['status']?.toString() ?? 'active',
    );
  }

  /// The stop used for the current trip, falling back to the other shift.
  String get routeName {
    if (morningStop.isNotEmpty) return morningStop;
    if (eveningStop.isNotEmpty) return eveningStop;
    return 'N/A';
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'rollNumber': rollNumber,
      'class': className,
      'photoUrl': photoUrl,
      'photoBase64': photoBase64,
      'embedding': embedding,
    };
  }

  ImageProvider? getProfileImage() {
    // The method uses base64Decode and MemoryImage if base64 is present
    if (photoBase64.isNotEmpty) {
      try {
        String b64 = photoBase64;
        if (b64.contains(',')) {
          b64 = b64.split(',')[1];
        }
        return MemoryImage(base64Decode(b64.trim()));
      } catch (e) {
        /* Fallback */
      }
    }

    if (photoUrl.isNotEmpty && photoUrl.startsWith('http')) {
      return NetworkImage(photoUrl);
    }

    return null;
  }

  /// The admin only stores the parent's email and phone number. Fall back to
  /// the part of the email before the @ so the dashboard has a name to show.
  static String _parentName(Map<String, dynamic> data) {
    final stored = data['parent_name']?.toString().trim() ?? '';
    if (stored.isNotEmpty) return stored;

    final email = data['parent_email']?.toString().trim() ?? '';
    if (email.contains('@')) {
      return email.split('@').first;
    }
    return 'Parent';
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}
