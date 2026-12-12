/// A pickup/drop stop configured by the admin web under
/// `buses/{busId}/routes/{morning|evening}`.
class BusStop {
  final String name;
  final double fee;

  const BusStop({required this.name, required this.fee});

  factory BusStop.fromMap(Map<String, dynamic> data) {
    return BusStop(
      name: data['name']?.toString() ?? '',
      fee: _toDouble(data['fee']),
    );
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}

/// A morning or evening route for a bus.
class BusRoute {
  final String type;
  final List<BusStop> stops;

  const BusRoute({required this.type, required this.stops});

  factory BusRoute.fromMap(String type, Map<String, dynamic> data) {
    final rawStops = data['stops'];
    final stops = rawStops is List
        ? rawStops
            .whereType<Map>()
            .map((stop) => BusStop.fromMap(Map<String, dynamic>.from(stop)))
            .where((stop) => stop.name.isNotEmpty)
            .toList()
        : <BusStop>[];

    return BusRoute(type: type, stops: stops);
  }

  double get totalFee => stops.fold(0, (sum, stop) => sum + stop.fee);
}
