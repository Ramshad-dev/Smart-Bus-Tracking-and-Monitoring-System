import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/bus_route_model.dart';
import '../services/attendance_service.dart';
import '../services/tracking_service.dart';

class DriverProvider extends ChangeNotifier {
  String _name = '';
  String _busNumber = '';
  String _busName = '';
  String _busStatus = '';
  int _studentLimit = 0;
  int _currentStrength = 0;
  String _route = '';
  String _email = '';
  String _phone = '';
  String _status = '';
  String _assignedBusId = '';
  bool _isLoading = false;
  bool _isStartingTrip = false;
  String? _tripError;
  List<BusStop> _morningStops = [];
  List<BusStop> _eveningStops = [];

  String get name => _name;
  String get busNumber => _busNumber;
  String get busName => _busName;
  String get busStatus => _busStatus;
  int get studentLimit => _studentLimit;
  int get currentStrength => _currentStrength;
  String get route => _route;
  String get email => _email;
  String get phone => _phone;
  String get status => _status;
  String get assignedBusId => _assignedBusId;
  bool get isLoading => _isLoading;
  bool get isStartingTrip => _isStartingTrip;
  String? get tripError => _tripError;
  List<BusStop> get morningStops => _morningStops;
  List<BusStop> get eveningStops => _eveningStops;

  /// Attendance is split into a morning and an evening shift, matching the
  /// shift value the admin web reads from the attendance documents.
  String get currentShift => AttendanceService.currentShift();

  List<BusStop> get currentStops =>
      currentShift == 'morning' ? _morningStops : _eveningStops;

  /// Human readable route for the current shift, e.g. "Stop A → Stop B".
  String get currentRouteLabel {
    final stops = currentStops;
    if (stops.isNotEmpty) {
      return stops.map((stop) => stop.name).join(' → ');
    }
    if (_route.isNotEmpty) return _route;
    return 'No Route Assigned';
  }

  bool get isTripActive =>
      TrackingService.instance.isRunning &&
      TrackingService.instance.activeBusId == _assignedBusId;

  Future<void> fetchDriverData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    _isLoading = true;
    notifyListeners();

    try {
      debugPrint("Fetching driver data for UID: ${user.uid} at drivers/${user.uid}");
      DocumentSnapshot? driverDoc;

      final docById =
          await FirebaseFirestore.instance.collection('drivers').doc(user.uid).get();
      if (docById.exists) {
        driverDoc = docById;
      } else {
        // Fallback to checking email
        final emailQuery = await FirebaseFirestore.instance
            .collection('drivers')
            .where('email', isEqualTo: user.email)
            .limit(1)
            .get();
        if (emailQuery.docs.isNotEmpty) {
          driverDoc = emailQuery.docs.first;
        } else {
          // Fallback to checking uid field
          final uidQuery = await FirebaseFirestore.instance
              .collection('drivers')
              .where('uid', isEqualTo: user.uid)
              .limit(1)
              .get();
          if (uidQuery.docs.isNotEmpty) {
            driverDoc = uidQuery.docs.first;
          }
        }
      }

      if (driverDoc != null && driverDoc.exists) {
        final data = driverDoc.data() as Map<String, dynamic>;
        _name = data['name']?.toString() ?? 'No Name Set';
        _email = data['email']?.toString() ?? 'No Email';
        _phone = data['phone']?.toString() ?? 'No Phone';
        _status = data['status']?.toString() ?? 'Unknown Status';
        _assignedBusId = data['assigned_bus_id']?.toString() ?? '';

        if (_assignedBusId.isNotEmpty) {
          try {
            final busDoc = await FirebaseFirestore.instance
                .collection('buses')
                .doc(_assignedBusId)
                .get();

            if (busDoc.exists && busDoc.data() != null) {
              final busData = busDoc.data()!;
              _busNumber = busData['bus_number']?.toString() ?? 'No Bus Assigned';
              _busName = busData['name']?.toString() ?? '';
              _busStatus = busData['status']?.toString() ?? 'inactive';
              _studentLimit =
                  int.tryParse(busData['student_limit']?.toString() ?? '') ?? 0;
              _currentStrength =
                  int.tryParse(busData['current_strength']?.toString() ?? '') ?? 0;
              _route = _busName.isNotEmpty ? _busName : 'No Route Assigned';

              // Routes live in buses/{busId}/routes/{morning|evening}.
              final routesSnap = await busDoc.reference.collection('routes').get();
              for (final routeDoc in routesSnap.docs) {
                final route = BusRoute.fromMap(routeDoc.id, routeDoc.data());
                if (route.type == 'morning') {
                  _morningStops = route.stops;
                } else if (route.type == 'evening') {
                  _eveningStops = route.stops;
                }
              }
            } else {
              _busNumber = 'Bus Not Found';
              _route = 'Route Not Found';
            }
          } catch (e) {
            debugPrint("Failed to fetch assigned bus doc: $e");
            _busNumber = 'Error Fetching Bus';
            _route = 'Error Fetching Route';
          }
        } else {
          _busNumber = 'No Bus Assigned';
          _route = 'No Route Assigned';
        }
      } else {
        _name = 'Unregistered Driver';
        _busNumber = 'Register under:';
        _route = 'drivers/${user.uid}';
      }
    } catch (e) {
      debugPrint("Error fetching driver data: $e");
      _name = 'Error fetching details';
      _busNumber = 'N/A';
      _route = 'N/A';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Starts publishing the driver's GPS position so the admin dashboard can
  /// show the live bus location, and clears any stale "on bus" list from a
  /// previous session.
  Future<bool> startTrip() async {
    if (_assignedBusId.isEmpty) {
      _tripError = 'No bus is assigned to this driver.';
      notifyListeners();
      return false;
    }

    _isStartingTrip = true;
    _tripError = null;
    notifyListeners();

    try {
      await AttendanceService.clearLiveAttendance(_assignedBusId);
      await TrackingService.instance.start(_assignedBusId);
      _busStatus = 'active';
      return true;
    } catch (e) {
      _tripError = 'Could not start live tracking: $e';
      return false;
    } finally {
      _isStartingTrip = false;
      notifyListeners();
    }
  }

  Future<void> endTrip() async {
    await TrackingService.instance.stop();
    // The admin "Live Students (On Bus)" panel reads this node, so clear it
    // when the trip ends instead of leaving the last shift on screen.
    await AttendanceService.clearLiveAttendance(_assignedBusId);
    _busStatus = 'inactive';
    notifyListeners();
  }

  void clearData() {
    unawaited(TrackingService.instance.stop());
    _name = '';
    _busNumber = '';
    _busName = '';
    _busStatus = '';
    _studentLimit = 0;
    _currentStrength = 0;
    _route = '';
    _email = '';
    _phone = '';
    _status = '';
    _assignedBusId = '';
    _morningStops = [];
    _eveningStops = [];
    _tripError = null;
    notifyListeners();
  }
}
