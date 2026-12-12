import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/student_model.dart';

/// Writes attendance in the same shape the admin web reads:
///
///   Firestore: attendance/{yyyy-MM-dd}/students/{studentId_shift}
///   Firestore: attendance/{yyyy-MM-dd_shift_studentId}   (parent history log)
///   RTDB:      buses/{busId}/attendance/{studentId_shift}
///
/// The admin dashboard reads the RTDB entry for "Live Students (On Bus)" and
/// the Firestore date document for the Attendance page.
class AttendanceService {
  static String dateKey([DateTime? when]) {
    final date = when ?? DateTime.now();
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  /// Morning trips are before noon, evening trips after.
  static String currentShift([DateTime? when]) {
    final date = when ?? DateTime.now();
    return date.hour < 12 ? 'morning' : 'evening';
  }

  static String timeLabel([DateTime? when]) {
    final date = when ?? DateTime.now();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  static Future<void> markPresent({
    required StudentModel student,
    required String driverUid,
    Position? position,
    String address = '',
  }) async {
    final now = DateTime.now();
    final date = dateKey(now);
    final shift = currentShift(now);
    final time = timeLabel(now);
    final geoPoint = position != null
        ? GeoPoint(position.latitude, position.longitude)
        : null;

    final attendance = {
      'studentId': student.studentId,
      'student_id': student.studentId,
      'studentName': student.name,
      'student_name': student.name,
      'admission_number': student.rollNumber,
      'bus_id': student.busId,
      'bus_no': student.busNo,
      'driverUid': driverUid,
      'shift': shift,
      'status': 'present',
      'date': date,
      'marked_at': time,
      'time': time,
      'timestamp': Timestamp.fromDate(now),
      'location': geoPoint,
      'locationAddress': address,
    };

    // The parent app reads this top-level history document. Write it on its
    // own so a stricter security rule on the nested admin path cannot stop the
    // parent from seeing the trip.
    final logId = '${date}_${shift}_${student.studentId}';
    await FirebaseFirestore.instance
        .collection('attendance')
        .doc(logId)
        .set({...attendance, 'id': logId}, SetOptions(merge: true));

    // The admin attendance page reads attendance/{date}/students/{...}.
    try {
      final dayRef =
          FirebaseFirestore.instance.collection('attendance').doc(date);
      final batch = FirebaseFirestore.instance.batch();
      batch.set(
        dayRef,
        {'date': date, 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
      batch.set(
        dayRef.collection('students').doc('${student.studentId}_$shift'),
        attendance,
        SetOptions(merge: true),
      );
      await batch.commit();
    } catch (e) {
      debugPrint('[ATTENDANCE] Could not write admin attendance document: $e');
    }

    // The admin dashboard reads this live RTDB snapshot.
    if (student.busId.isNotEmpty) {
      try {
        await FirebaseDatabase.instance
            .ref('buses/${student.busId}/attendance/${student.studentId}_$shift')
            .set({
          'name': student.name,
          'student_name': student.name,
          'admission_number': student.rollNumber,
          'bus_no': student.busNo,
          'shift': shift,
          'status': 'present',
          'time': time,
          'timestamp': ServerValue.timestamp,
          'locationAddress': address,
        });
      } catch (e) {
        debugPrint('[ATTENDANCE] Could not publish live bus attendance: $e');
      }
    }
  }

  /// Clears the live on-bus list for a bus when the driver starts or ends a
  /// session.
  static Future<void> clearLiveAttendance(String busId) async {
    if (busId.isEmpty) return;
    try {
      await FirebaseDatabase.instance
          .ref('buses/$busId/attendance')
          .remove();
    } catch (_) {
      // The live panel is best-effort; Firestore attendance is already saved.
    }
  }
}
