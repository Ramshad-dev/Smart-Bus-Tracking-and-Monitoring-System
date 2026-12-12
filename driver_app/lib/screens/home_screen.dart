import 'dart:ui';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/bus_route_model.dart';
import '../models/student_model.dart';
import '../providers/driver_provider.dart';
import '../utils/page_transitions.dart';
import '../widgets/animated_button.dart';
import 'camera_screen.dart';
import 'login_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<StudentModel> _lastSessionStudents = [];
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<DriverProvider>(context, listen: false).fetchDriverData();
    });
  }

  Future<void> _logout() async {
    final driverData = Provider.of<DriverProvider>(context, listen: false);
    try {
      if (driverData.isTripActive) {
        await driverData.endTrip();
      }
    } catch (_) {
      // Logging out must still work if the network is unavailable.
    }
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      driverData.clearData();
      Navigator.of(context).pushReplacement(fadeRoute(const LoginScreen()));
    }
  }

  String _getGreeting() {
    var hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning,';
    if (hour < 17) return 'Good Afternoon,';
    return 'Good Evening,';
  }

  void _showMessage(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: error ? Colors.redAccent : Colors.black.withOpacity(0.85),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _toggleTrip() async {
    if (_isBusy) return;
    final driverData = Provider.of<DriverProvider>(context, listen: false);
    setState(() => _isBusy = true);
    try {
      if (driverData.isTripActive) {
        await driverData.endTrip();
        _showMessage('Live tracking stopped.');
      } else {
        final started = await driverData.startTrip();
        _showMessage(
          started ? 'Live tracking started.' : (driverData.tripError ?? 'Could not start tracking.'),
          error: !started,
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _startAttendance() async {
    final driverData = Provider.of<DriverProvider>(context, listen: false);

    if (driverData.assignedBusId.isEmpty) {
      _showMessage('No bus is assigned to this driver yet.', error: true);
      return;
    }

    // The admin dashboard can only show a live location when a trip is active.
    if (!driverData.isTripActive) {
      final started = await driverData.startTrip();
      if (!started) {
        _showMessage(
          driverData.tripError ?? 'Live tracking could not start.',
          error: true,
        );
      }
      if (!mounted) return;
    }

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CameraScreen(busId: driverData.assignedBusId),
      ),
    );

    if (!mounted) return;

    if (result is List) {
      if (result.isNotEmpty) {
        final students = result.map((e) => e['student'] as StudentModel).toList();
        setState(() {
          _lastSessionStudents = students;
        });
      } else {
        setState(() {
          _lastSessionStudents = [];
        });
        _showMessage('No students marked in this session.');
      }
    }
  }

  void _showSummaryDialog(List<StudentModel> markedStudents) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Colors.black.withOpacity(0.85),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: Colors.white.withOpacity(0.2), width: 1.5),
          ),
          title: const Row(
            children: [
              Icon(Icons.fact_check, color: Colors.greenAccent, size: 28),
              SizedBox(width: 12),
              Text('Session Summary',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Container(
            width: double.maxFinite,
            constraints: const BoxConstraints(maxHeight: 400),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: markedStudents.length,
              itemBuilder: (context, index) {
                final student = markedStudents[index];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: Colors.white.withOpacity(0.2),
                    backgroundImage: student.getProfileImage(),
                    child: student.getProfileImage() == null
                        ? const Icon(Icons.person, color: Colors.white70)
                        : null,
                  ),
                  title: Text(student.name,
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold)),
                  subtitle: Text('Roll No: ${student.rollNumber}',
                      style: const TextStyle(color: Colors.white70)),
                  trailing: const Icon(Icons.check_circle,
                      color: Colors.greenAccent, size: 20),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK',
                  style: TextStyle(
                      color: Colors.greenAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 16)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final driverData = Provider.of<DriverProvider>(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.account_circle, size: 28),
          tooltip: 'Driver Details',
          onPressed: () => _showDriverDetails(driverData),
        ),
        title: const Text('FaceIt! Dashboard', style: TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: _logout,
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset("assets/background.jpg", fit: BoxFit.cover),
          Container(color: Colors.black.withOpacity(0.3)),
          driverData.isLoading
              ? const Center(child: CircularProgressIndicator(color: Colors.white))
              : SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _getGreeting(),
                          style: const TextStyle(
                              fontSize: 18,
                              color: Colors.white70,
                              fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          driverData.name.isEmpty ? 'Driver' : driverData.name,
                          style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              color: Colors.white),
                        ),
                        const SizedBox(height: 24),
                        _glassCard(
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.25),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.directions_bus,
                                    size: 40, color: Colors.white),
                              ),
                              const SizedBox(width: 20),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Active Bus',
                                        style: TextStyle(
                                            color: Colors.white70, fontSize: 14)),
                                    const SizedBox(height: 4),
                                    Text(
                                      driverData.busNumber.isEmpty
                                          ? 'Not Assigned'
                                          : driverData.busNumber,
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 22,
                                          fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        _statusPill(
                                          text: driverData.busStatus.isEmpty
                                              ? 'inactive'
                                              : driverData.busStatus,
                                          active: driverData.busStatus == 'active',
                                        ),
                                        if (driverData.studentLimit > 0) ...[
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              '${driverData.currentStrength}/${driverData.studentLimit} students',
                                              style: TextStyle(
                                                  color: Colors.white.withOpacity(0.75),
                                                  fontSize: 12),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        _glassCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    driverData.isTripActive
                                        ? Icons.gps_fixed
                                        : Icons.gps_not_fixed,
                                    color: driverData.isTripActive
                                        ? Colors.greenAccent
                                        : Colors.white70,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'Live Tracking',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold),
                                  ),
                                  const Spacer(),
                                  Text(
                                    driverData.isTripActive ? 'LIVE' : 'OFF',
                                    style: TextStyle(
                                      color: driverData.isTripActive
                                          ? Colors.greenAccent
                                          : Colors.white54,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                driverData.isTripActive
                                    ? 'Your location is being shared with the admin dashboard.'
                                    : 'Start a trip so the admin dashboard can see this bus live.',
                                style: TextStyle(
                                    color: Colors.white.withOpacity(0.75),
                                    fontSize: 13),
                              ),
                              const SizedBox(height: 14),
                              SizedBox(
                                height: 46,
                                child: ElevatedButton.icon(
                                  onPressed: _isBusy ? null : _toggleTrip,
                                  icon: Icon(
                                    driverData.isTripActive
                                        ? Icons.stop_circle_outlined
                                        : Icons.play_circle_outline,
                                    size: 20,
                                  ),
                                  label: Text(
                                    driverData.isTripActive ? 'End Trip' : 'Start Trip',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: driverData.isTripActive
                                        ? Colors.redAccent.withOpacity(0.85)
                                        : Colors.green.withOpacity(0.75),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14)),
                                    elevation: 0,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        _glassCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Current Route (${driverData.currentShift})',
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 14),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                driverData.currentRouteLabel,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600),
                              ),
                              if (driverData.currentStops.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: driverData.currentStops
                                      .map((stop) => _stopChip(stop))
                                      .toList(),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 28),
                        AnimatedButton(
                          onPressed: _startAttendance,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 24),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                      color: Colors.white.withOpacity(0.4),
                                      width: 1.5),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: const [
                                    Icon(Icons.camera_alt, size: 28, color: Colors.white),
                                    SizedBox(width: 12),
                                    Text(
                                      'START ATTENDANCE',
                                      style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                          letterSpacing: 1.2),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (_lastSessionStudents.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          AnimatedButton(
                            onPressed: () => _showSummaryDialog(_lastSessionStudents),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 18),
                                  decoration: BoxDecoration(
                                    color: Colors.greenAccent.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                        color: Colors.greenAccent.withOpacity(0.4),
                                        width: 1.5),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: const [
                                      Icon(Icons.fact_check,
                                          size: 24, color: Colors.greenAccent),
                                      SizedBox(width: 12),
                                      Text(
                                        'VIEW LAST ATTENDANCE',
                                        style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                            letterSpacing: 1.1),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _glassCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.15),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.4), width: 1.5),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _statusPill({required String text, required bool active}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: (active ? Colors.greenAccent : Colors.white).withOpacity(0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: active ? Colors.greenAccent : Colors.white.withOpacity(0.4),
        ),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: active ? Colors.greenAccent : Colors.white70,
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _stopChip(BusStop stop) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.location_on, size: 14, color: Colors.white70),
          const SizedBox(width: 4),
          Text(
            stop.name,
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
          if (stop.fee > 0) ...[
            const SizedBox(width: 6),
            Text(
              '₹${stop.fee.toStringAsFixed(0)}',
              style: TextStyle(
                  color: Colors.white.withOpacity(0.6), fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  void _showDriverDetails(DriverProvider driverData) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.black.withOpacity(0.85),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Colors.white.withOpacity(0.2), width: 1.5),
        ),
        title: const Row(
          children: [
            Icon(Icons.account_circle, color: Colors.white, size: 28),
            SizedBox(width: 12),
            Text('Driver Details',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Name: ${driverData.name.isEmpty ? "Unknown" : driverData.name}',
                style: const TextStyle(color: Colors.white, fontSize: 16)),
            const SizedBox(height: 12),
            Text('Email: ${driverData.email.isEmpty ? "Unknown" : driverData.email}',
                style: const TextStyle(color: Colors.white70, fontSize: 14)),
            const SizedBox(height: 8),
            Text('Phone: ${driverData.phone.isEmpty ? "Unknown" : driverData.phone}',
                style: const TextStyle(color: Colors.white70, fontSize: 14)),
            const SizedBox(height: 8),
            Text('Status: ${driverData.status.isEmpty ? "Unknown" : driverData.status}',
                style: const TextStyle(color: Colors.white70, fontSize: 14)),
            const SizedBox(height: 16),
            const Text('Assigned Bus Details',
                style: TextStyle(
                    color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
                'Bus: ${driverData.busNumber.isEmpty ? "Unassigned" : driverData.busNumber}',
                style: const TextStyle(color: Colors.white70, fontSize: 14)),
            const SizedBox(height: 8),
            Text('Route: ${driverData.currentRouteLabel}',
                style: const TextStyle(color: Colors.white70, fontSize: 14)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close',
                style: TextStyle(
                    color: Colors.greenAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
