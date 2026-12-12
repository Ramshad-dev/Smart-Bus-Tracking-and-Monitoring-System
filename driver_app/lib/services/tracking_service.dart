import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Publishes the driver's GPS position to the Realtime Database in the shape
/// the admin dashboard expects:
///
///   buses/{busId}/tracking/{latitude, longitude, speed, last_updated}
///   buses/{busId}/status = active|inactive
///   buses/{busId}/last_seen
///
/// It also mirrors the active status to Firestore so the bus list shows it.
class TrackingService {
  TrackingService._();

  static final TrackingService instance = TrackingService._();

  StreamSubscription<Position>? _positionSubscription;
  String? _busId;

  bool get isRunning => _positionSubscription != null;
  String? get activeBusId => _busId;

  Future<void> start(String busId) async {
    if (busId.isEmpty) return;
    if (_busId == busId && _positionSubscription != null) return;

    // Fail before we tell the admin the bus is live, so a denied permission or
    // disabled location service does not leave a phantom "active" bus.
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Location permission is required for live tracking.');
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('Turn on location services to share the bus location.');
    }

    await stop(updateStatus: false);

    _busId = busId;
    final busRef = FirebaseDatabase.instance.ref('buses/$busId');

    try {
      await busRef.child('status').set('active');
      await busRef.child('last_seen').set(ServerValue.timestamp);
      await busRef.child('status').onDisconnect().set('inactive');
      await busRef.child('last_seen').onDisconnect().set(ServerValue.timestamp);
    } catch (e) {
      debugPrint('[TRACKING] Failed to publish active status: $e');
    }

    try {
      await FirebaseFirestore.instance
          .collection('buses')
          .doc(busId)
          .update({'status': 'active'});
    } catch (e) {
      debugPrint('[TRACKING] Failed to update Firestore bus status: $e');
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      await _publish(position);
    } catch (e) {
      debugPrint('[TRACKING] Initial position unavailable: $e');
    }

    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).listen(
      _publish,
      onError: (Object error) {
        debugPrint('[TRACKING] Position stream error: $error');
      },
    );
  }

  Future<void> _publish(Position position) async {
    final busId = _busId;
    if (busId == null) return;

    final speed = position.speed;
    final speedKmh =
        speed.isFinite && speed > 0 ? (speed * 3.6).roundToDouble() : 0.0;

    final busRef = FirebaseDatabase.instance.ref('buses/$busId');
    try {
      await busRef.child('tracking').set({
        'latitude': position.latitude,
        'longitude': position.longitude,
        'speed': speedKmh,
        'last_updated': ServerValue.timestamp,
      });
      await busRef.child('last_seen').set(ServerValue.timestamp);
    } catch (e) {
      debugPrint('[TRACKING] Failed to publish position: $e');
    }
  }

  Future<void> stop({bool updateStatus = true}) async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;

    final busId = _busId;
    _busId = null;
    if (busId == null) return;

    final busRef = FirebaseDatabase.instance.ref('buses/$busId');
    try {
      await busRef.child('status').onDisconnect().cancel();
      await busRef.child('last_seen').onDisconnect().cancel();
    } catch (_) {
      // Ignore cleanup failures.
    }

    if (!updateStatus) return;

    try {
      await busRef.child('status').set('inactive');
      await busRef.child('last_seen').set(ServerValue.timestamp);
    } catch (e) {
      debugPrint('[TRACKING] Failed to publish inactive status: $e');
    }

    try {
      await FirebaseFirestore.instance
          .collection('buses')
          .doc(busId)
          .update({'status': 'inactive'});
    } catch (e) {
      debugPrint('[TRACKING] Failed to update Firestore bus status: $e');
    }
  }
}
