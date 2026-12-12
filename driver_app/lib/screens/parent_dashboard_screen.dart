import 'dart:convert';
import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/fee_model.dart';
import '../models/student_model.dart';
import '../providers/parent_provider.dart';
import 'login_screen.dart';

class ParentDashboardScreen extends StatelessWidget {
  const ParentDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final parentProvider = Provider.of<ParentProvider>(context);
    final student = parentProvider.linkedStudent;

    if (student == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Parent Portal', style: TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await parentProvider.logout();
              if (context.mounted) {
                Navigator.pushReplacement(
                  context,
                  PageRouteBuilder(
                    pageBuilder: (_, __, ___) => const LoginScreen(),
                    transitionsBuilder: (context, animation, _, child) =>
                        FadeTransition(opacity: animation, child: child),
                  ),
                );
              }
            },
          )
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            "assets/bg.png",
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          ),
          Container(color: Colors.black.withOpacity(0.4)),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 10),
                  Text(
                    'Welcome, ${student.parentName}',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _buildGlassCard(
                    child: Row(
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: Colors.white.withOpacity(0.5), width: 2),
                            image: student.getProfileImage() != null
                                ? DecorationImage(
                                    image: student.getProfileImage()!,
                                    fit: BoxFit.cover)
                                : null,
                          ),
                          child: student.getProfileImage() == null
                              ? const Icon(Icons.person, color: Colors.white70, size: 40)
                              : null,
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                student.name,
                                style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Class: ${student.className} | Roll: ${student.rollNumber}',
                                style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.white.withOpacity(0.7)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text('Live Bus Location',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                  const SizedBox(height: 12),
                  _buildLiveTrackingCard(student),
                  const SizedBox(height: 20),
                  const Text('Live Activity',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                  const SizedBox(height: 12),
                  _buildAttendanceCard(student),
                  const SizedBox(height: 20),
                  const Text('Transport Details',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                  const SizedBox(height: 12),
                  _buildTransportCard(context, student),
                  const SizedBox(height: 20),
                  const Text('Fee Details',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                  const SizedBox(height: 12),
                  _buildFeesCard(student),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveTrackingCard(StudentModel student) {
    if (student.busId.isEmpty) {
      return _buildGlassCard(
        child: _emptyState(
          icon: Icons.directions_bus,
          message: 'No bus assigned yet.',
        ),
      );
    }

    return StreamBuilder<DatabaseEvent>(
      stream: FirebaseDatabase.instance.ref('buses/${student.busId}').onValue,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildGlassCard(
            child: _emptyState(
              icon: Icons.cloud_off,
              message: 'Live bus location is unavailable right now.',
            ),
          );
        }

        final value = snapshot.data?.snapshot.value;
        final busData = value is Map
            ? Map<String, dynamic>.from(value)
            : <String, dynamic>{};
        final trackingValue = busData['tracking'];
        final tracking = trackingValue is Map
            ? Map<String, dynamic>.from(trackingValue)
            : <String, dynamic>{};

        final status = busData['status']?.toString() ?? 'inactive';
        final active = status.toLowerCase() == 'active';
        final speed = _toDouble(tracking['speed']);
        final updated = _millisToDate(tracking['last_updated']);
        final updatedText = updated == null
            ? 'No location reported yet'
            : 'Updated ${DateFormat('h:mm a').format(updated)}';

        return _buildGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: (active ? Colors.greenAccent : Colors.white)
                          .withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      active ? Icons.directions_bus : Icons.directions_bus_outlined,
                      color: active ? Colors.greenAccent : Colors.white70,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Bus Status',
                          style: TextStyle(fontSize: 14, color: Colors.white70),
                        ),
                        Text(
                          active ? 'On the way' : 'Not on a trip',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: active ? Colors.greenAccent : Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _statusPill(
                    text: status.toUpperCase(),
                    active: active,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.speed, size: 16, color: Colors.white70),
                  const SizedBox(width: 6),
                  Text(
                    '${speed.toStringAsFixed(0)} km/h',
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  const SizedBox(width: 16),
                  const Icon(Icons.update, size: 16, color: Colors.white70),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      updatedText,
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAttendanceCard(StudentModel student) {
    return StreamBuilder<QuerySnapshot>(
      // Filter only on studentId so Firestore does not require a composite
      // index; timestamp sorting is done locally below.
      stream: FirebaseFirestore.instance
          .collection('attendance')
          .where('studentId', isEqualTo: student.studentId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildGlassCard(
            child: const Center(
                child: CircularProgressIndicator(color: Colors.white)),
          );
        }

        final docs = snapshot.data?.docs.toList() ?? [];
        docs.sort((a, b) {
          final aDate = _attendanceTime(a.data() as Map<String, dynamic>);
          final bDate = _attendanceTime(b.data() as Map<String, dynamic>);
          return (bDate ?? DateTime(0)).compareTo(aDate ?? DateTime(0));
        });

        if (docs.isEmpty) {
          return _buildGlassCard(
            child: _emptyState(
              icon: Icons.info_outline,
              message: 'No attendance records yet',
            ),
          );
        }

        final latest = docs.first.data() as Map<String, dynamic>;
        final latestTime = _attendanceTime(latest);
        final address = latest['locationAddress']?.toString() ??
            latest['stop_name']?.toString() ??
            'Unknown location';
        final shift = _capitalize(latest['shift']?.toString(), 'Morning');
        final status = _capitalize(latest['status']?.toString(), 'Present');

        return _buildGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.greenAccent.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check_circle,
                        color: Colors.greenAccent, size: 30),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          latestTime == null
                              ? 'Scanned on Bus'
                              : 'Scanned ${DateFormat('MMM d, yyyy').format(latestTime)}',
                          style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$shift shift'
                          '${latestTime == null ? '' : ' at ${DateFormat('h:mm a').format(latestTime)}'}'
                          ' · $status',
                          style: const TextStyle(
                              fontSize: 13,
                              color: Colors.greenAccent,
                              fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.location_on, color: Colors.white70, size: 14),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      address,
                      style: TextStyle(
                          fontSize: 13, color: Colors.white.withOpacity(0.8)),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (docs.length > 1) ...[
                const Divider(color: Colors.white24, height: 24),
                const Text(
                  'Earlier trips',
                  style: TextStyle(
                      fontSize: 13,
                      color: Colors.white54,
                      fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                ...docs.skip(1).take(4).map((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final time = _attendanceTime(data);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        const Icon(Icons.circle,
                            size: 6, color: Colors.white54),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            time == null
                                ? (data['marked_at']?.toString() ?? 'Recorded')
                                : DateFormat('MMM d, h:mm a').format(time),
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 12),
                          ),
                        ),
                        Text(
                          (data['shift']?.toString() ?? 'morning'),
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 12),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildTransportCard(BuildContext context, StudentModel student) {
    return FutureBuilder<_TransportInfo>(
      future: _loadTransportInfo(student),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildGlassCard(
            child: const Center(
                child: CircularProgressIndicator(color: Colors.white)),
          );
        }

        final info = snapshot.data ?? const _TransportInfo();
        final bus = info.bus;
        final driver = info.driver;
        final busNumber = bus?['bus_number']?.toString().isNotEmpty == true
            ? bus!['bus_number'].toString()
            : student.busNo.isNotEmpty
                ? student.busNo
                : 'N/A';
        final busName = bus?['name']?.toString() ?? '';
        final status = bus?['status']?.toString() ?? 'inactive';
        final capacity = _toInt(bus?['student_limit']);
        final strength = _toInt(bus?['current_strength']);
        final driverName = driver?['name']?.toString() ?? 'No Driver Assigned';

        return _buildGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.directions_bus, color: Colors.white70, size: 40),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bus #$busNumber${busName.isEmpty ? '' : ' · $busName'}',
                          style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Driver: $driverName',
                          style: TextStyle(
                              fontSize: 14, color: Colors.white.withOpacity(0.85)),
                        ),
                        if (capacity > 0) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Seats: $strength / $capacity',
                            style: TextStyle(
                                fontSize: 12,
                                color: Colors.white.withOpacity(0.65)),
                          ),
                        ],
                      ],
                    ),
                  ),
                  _statusPill(text: status.toUpperCase(), active: status == 'active'),
                ],
              ),
              const Divider(color: Colors.white24, height: 28),
              _routeRow(
                label: 'Morning',
                stop: student.morningStop,
                fee: student.morningFee,
              ),
              const SizedBox(height: 8),
              _routeRow(
                label: 'Evening',
                stop: student.eveningStop,
                fee: student.eveningFee,
              ),
              if (driver != null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () =>
                        _showDriverDetailsDialog(context, driver, bus, student),
                    icon: const Icon(Icons.visibility, size: 18, color: Colors.white),
                    label: const Text('View Driver & Bus Details',
                        style: TextStyle(color: Colors.white)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white.withOpacity(0.2),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      alignment: Alignment.centerLeft,
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildFeesCard(StudentModel student) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('fees')
          .where('studentId', isEqualTo: student.studentId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildGlassCard(
            child: const Center(
                child: CircularProgressIndicator(color: Colors.white)),
          );
        }

        final fees = (snapshot.data?.docs ?? [])
            .map((doc) =>
                FeeModel.fromMap(doc.id, doc.data() as Map<String, dynamic>))
            .toList();
        fees.sort((a, b) {
          final aDate = a.dueDate ?? a.createdAt ?? DateTime(0);
          final bDate = b.dueDate ?? b.createdAt ?? DateTime(0);
          return bDate.compareTo(aDate);
        });

        final pending = fees.where((fee) => !fee.isPaid).toList();
        final totalDue = pending.fold<double>(0, (subtotal, fee) => subtotal + fee.amount);
        final totalBilled = fees.fold<double>(0, (subtotal, fee) => subtotal + fee.amount);
        final hasPending = pending.isNotEmpty;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildGlassCard(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasPending ? 'Total Outstanding' : 'Total Billed',
                        style: const TextStyle(fontSize: 16, color: Colors.white),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '₹${_money(hasPending ? totalDue : totalBilled)}',
                        style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.white),
                      ),
                      if (pending.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Next due ${_feeDueLabel(pending.first)}',
                          style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withOpacity(0.7)),
                        ),
                      ],
                    ],
                  ),
                  _statusPill(
                    text: hasPending ? 'PENDING' : 'CLEARED',
                    active: !hasPending,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (fees.isEmpty)
              _buildGlassCard(
                child: _emptyState(
                  icon: Icons.receipt_long,
                  message:
                      'No fee records yet. Total route fee: ₹${_money(student.totalFee)}',
                ),
              )
            else
              _buildGlassCard(
                child: Column(
                  children: [
                    for (var i = 0; i < fees.length; i++) ...[
                      if (i > 0) const Divider(color: Colors.white24, height: 20),
                      _feeRow(fees[i]),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _feeRow(FeeModel fee) {
    final overdue = fee.isOverdue;
    final statusText = fee.isPaid
        ? 'PAID'
        : overdue
            ? 'OVERDUE'
            : 'PENDING';
    final statusColor = fee.isPaid
        ? Colors.greenAccent
        : overdue
            ? Colors.redAccent
            : Colors.orangeAccent;

    String cycle = fee.cycle;
    if (cycle.isEmpty && fee.createdAt != null) {
      cycle = DateFormat('MMM yyyy').format(fee.createdAt!);
    }

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                [
                  if (cycle.isNotEmpty) cycle,
                  if (fee.year != null) '${fee.year}',
                ].join(' · '),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 3),
              Text(
                'Due ${_feeDueLabel(fee)}'
                '${fee.paidAt != null ? ' · Paid ${DateFormat('MMM d').format(fee.paidAt!)}' : ''}',
                style: TextStyle(
                    color: Colors.white.withOpacity(0.65), fontSize: 12),
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '₹${_money(fee.amount)}',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 3),
            Text(
              statusText,
              style: TextStyle(
                  color: statusColor,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5),
            ),
          ],
        ),
      ],
    );
  }

  Widget _routeRow({required String label, required String stop, required double fee}) {
    return Row(
      children: [
        SizedBox(
          width: 70,
          child: Text(
            label,
            style: TextStyle(
                color: Colors.white.withOpacity(0.6), fontSize: 12),
          ),
        ),
        Expanded(
          child: Text(
            stop.isEmpty ? 'Not selected' : stop,
            style: const TextStyle(color: Colors.white, fontSize: 14),
          ),
        ),
        if (fee > 0)
          Text(
            '₹${_money(fee)}',
            style: TextStyle(
                color: Colors.white.withOpacity(0.7), fontSize: 13),
          ),
      ],
    );
  }

  Widget _emptyState({required IconData icon, required String message}) {
    return Column(
      children: [
        Icon(icon, color: Colors.white70, size: 40),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 15),
        ),
      ],
    );
  }

  Widget _statusPill({required String text, required bool active}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: (active ? Colors.greenAccent : Colors.orangeAccent).withOpacity(0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: active ? Colors.greenAccent : Colors.orangeAccent),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: active ? Colors.greenAccent : Colors.orangeAccent,
          fontWeight: FontWeight.bold,
          fontSize: 11,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget _buildGlassCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.15),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.4), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                spreadRadius: 2,
              )
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  void _showDriverDetailsDialog(
    BuildContext context,
    Map<String, dynamic> driverData,
    Map<String, dynamic>? busData,
    StudentModel student,
  ) {
    final photoBase64 = busData?['permit_photo_base64'] as String?;
    ImageProvider? photoProvider;
    if (photoBase64 != null && photoBase64.isNotEmpty) {
      try {
        String b64 = photoBase64;
        if (b64.contains(',')) {
          b64 = b64.split(',')[1];
        }
        photoProvider = MemoryImage(base64Decode(b64.trim()));
      } catch (e) {
        // Ignore malformed permit images.
      }
    }

    final busNumber = busData?['bus_number']?.toString() ??
        (student.busNo.isNotEmpty ? student.busNo : 'N/A');
    final busStatus = busData?['status']?.toString() ?? 'inactive';
    final capacity = _toInt(busData?['student_limit']);
    final strength = _toInt(busData?['current_strength']);

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.6),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: Colors.white.withOpacity(0.3), width: 1.5),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Driver Details',
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
                    const SizedBox(height: 20),
                    if (photoProvider != null)
                      Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: Colors.white.withOpacity(0.5), width: 2),
                          image: DecorationImage(
                              image: photoProvider, fit: BoxFit.cover),
                        ),
                      )
                    else
                      const Icon(Icons.drive_eta, size: 60, color: Colors.white70),
                    const SizedBox(height: 20),
                    _buildDetailRow('Name',
                        driverData['name']?.toString() ?? 'N/A'),
                    const SizedBox(height: 10),
                    _buildDetailRow('Phone',
                        driverData['phone']?.toString() ?? 'N/A'),
                    const SizedBox(height: 10),
                    _buildDetailRow('Email',
                        driverData['email']?.toString() ?? 'N/A'),
                    const SizedBox(height: 10),
                    _buildDetailRow('Bus Number', busNumber),
                    const SizedBox(height: 10),
                    _buildDetailRow('Bus Status', busStatus.toUpperCase()),
                    const SizedBox(height: 10),
                    _buildDetailRow(
                      'Capacity',
                      capacity > 0 ? '$strength / $capacity' : 'N/A',
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white.withOpacity(0.2),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'),
                      ),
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

  Widget _buildDetailRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 16)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
                color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  Future<_TransportInfo> _loadTransportInfo(StudentModel student) async {
    if (student.busId.isEmpty) return const _TransportInfo();

    Map<String, dynamic>? bus;
    Map<String, dynamic>? driver;

    try {
      final busDoc = await FirebaseFirestore.instance
          .collection('buses')
          .doc(student.busId)
          .get();
      if (busDoc.exists) bus = busDoc.data();

      final drivers = await FirebaseFirestore.instance
          .collection('drivers')
          .where('assigned_bus_id', isEqualTo: student.busId)
          .limit(1)
          .get();
      if (drivers.docs.isNotEmpty) {
        driver = drivers.docs.first.data();
      }
    } catch (e) {
      debugPrint('Transport details error: $e');
    }

    return _TransportInfo(bus: bus, driver: driver);
  }

  DateTime? _attendanceTime(Map<String, dynamic> data) {
    final timestamp = data['timestamp'];
    if (timestamp is Timestamp) return timestamp.toDate();
    if (timestamp is int) return DateTime.fromMillisecondsSinceEpoch(timestamp);

    final markedAt = data['marked_at']?.toString() ??
        data['time']?.toString();
    if (markedAt != null && markedAt.contains(':')) {
      final parts = markedAt.split(':');
      if (parts.length >= 2) {
        final hour = int.tryParse(parts[0]);
        final minute = int.tryParse(parts[1]);
        final date = data['date']?.toString();
        final day = date == null ? DateTime.now() : DateTime.tryParse(date);
        if (hour != null && minute != null && day != null) {
          return DateTime(day.year, day.month, day.day, hour, minute);
        }
      }
    }
    return null;
  }

  String _feeDueLabel(FeeModel fee) {
    if (fee.dueDate == null) return 'not set';
    return DateFormat('MMM d, yyyy').format(fee.dueDate!);
  }

  String _money(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(2);
  }

  static String _capitalize(String? value, String fallback) {
    final text = (value == null || value.trim().isEmpty) ? fallback : value.trim();
    return text[0].toUpperCase() + text.substring(1);
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  static int _toInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static DateTime? _millisToDate(dynamic value) {
    final millis = value is num ? value.toInt() : int.tryParse(value?.toString() ?? '');
    if (millis == null || millis <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }
}

class _TransportInfo {
  final Map<String, dynamic>? bus;
  final Map<String, dynamic>? driver;

  const _TransportInfo({this.bus, this.driver});
}
