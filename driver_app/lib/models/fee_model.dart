import 'package:cloud_firestore/cloud_firestore.dart';

/// A fee record produced by the admin web (`fees` collection).
class FeeModel {
  final String id;
  final String studentId;
  final double amount;
  final String cycle;
  final int? year;
  final String status;
  final DateTime? dueDate;
  final DateTime? paidAt;
  final DateTime? createdAt;

  FeeModel({
    required this.id,
    required this.studentId,
    required this.amount,
    required this.cycle,
    this.year,
    required this.status,
    this.dueDate,
    this.paidAt,
    this.createdAt,
  });

  bool get isPaid => status.toLowerCase() == 'paid';

  bool get isOverdue {
    if (isPaid || dueDate == null) return false;
    return dueDate!.isBefore(DateTime.now());
  }

  factory FeeModel.fromMap(String documentId, Map<String, dynamic> data) {
    return FeeModel(
      id: documentId,
      studentId: data['studentId']?.toString() ?? '',
      amount: _toDouble(data['amount']),
      cycle: data['cycle']?.toString() ?? '',
      year: int.tryParse(data['year']?.toString() ?? ''),
      status: data['status']?.toString() ?? 'pending',
      dueDate: _toDateTime(data['dueDate']),
      paidAt: _toDateTime(data['paidAt']),
      createdAt: _toDateTime(data['createdAt']),
    );
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  static DateTime? _toDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
