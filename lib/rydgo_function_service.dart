import 'dart:convert';
import 'package:appwrite/appwrite.dart';
import 'package:appwrite/enums.dart' as enums;
import 'appwrite_config.dart';

/// Calls trusted Appwrite Functions using a short-lived user JWT.
class RydgoFunctionService {
  static final Functions _functions = Functions(RydgoBackend.client);

  static Future<Map<String, dynamic>> provisionProfile({
    required String fullName,
  }) async {
    return _execute(
      functionId: 'rydgo-profile-provision',
      body: {'fullName': fullName},
    );
  }

  static Future<Map<String, dynamic>> submitDriverApplication({
    required String vehicleType,
    required String registrationNumber,
    required String model,
  }) async {
    return _execute(
      functionId: 'rydgo-driver-apply',
      body: {
        'vehicleType': vehicleType,
        'registrationNumber': registrationNumber,
        'model': model,
      },
    );
  }

  static Future<Map<String, dynamic>> requestRide({
    required String pickup,
    required String destination,
    required String vehicleType,
    required double pickupLatitude,
    required double pickupLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  }) async {
    return _execute(
      functionId: 'rydgo-driver-apply',
      body: {
        'action': 'ride_request',
        'pickup': pickup,
        'destination': destination,
        'vehicleType': vehicleType,
        'pickupLatitude': pickupLatitude,
        'pickupLongitude': pickupLongitude,
        'destinationLatitude': destinationLatitude,
        'destinationLongitude': destinationLongitude,
      },
    );
  }

  static Future<Map<String, dynamic>> setDriverOnline(bool online) async {
    return _execute(
      functionId: 'rydgo-driver-apply',
      body: {'action': online ? 'driver_set_online' : 'driver_set_offline'},
    );
  }

  static Future<List<Map<String, dynamic>>> myActiveDriverRides() async {
    final result = await _execute(functionId: 'rydgo-driver-apply', body: {'action': 'driver_my_active_rides'});
    final rows = result['rides'];
    if (rows is! List) return <Map<String, dynamic>>[];
    return rows.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList();
  }
  static Future<List<Map<String, dynamic>>> availableDriverRides() async {
    final result = await _execute(
      functionId: 'rydgo-driver-apply',
      body: {'action': 'driver_available_rides'},
    );
    final rows = result['rides'];
    if (rows is! List) return <Map<String, dynamic>>[];
    return rows.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList();
  }

  static Future<Map<String, dynamic>> updateDriverLocation({
    required double latitude,
    required double longitude,
    required double accuracy,
    required double heading,
    required double speed,
  }) async {
    return _execute(
      functionId: 'rydgo-driver-apply',
      body: {
        'action': 'driver_location_update',
        'latitude': latitude,
        'longitude': longitude,
        'accuracy': accuracy,
        'heading': heading,
        'speed': speed,
      },
    );
  }

  static Future<List<Map<String, dynamic>>> riderMyRides() async {
    final result = await _execute(
      functionId: 'rydgo-driver-apply',
      body: {'action': 'rider_my_rides'},
    );
    final rows = result['rides'];
    if (rows is! List) return <Map<String, dynamic>>[];
    return rows.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList();
  }

  static Future<Map<String, dynamic>> cancelRiderRide(String rideId) async {
    final cleanId = rideId.trim();
    if (cleanId.isEmpty) throw ArgumentError('Ride ID is required.');
    return _execute(
      functionId: 'rydgo-driver-apply',
      body: {'action': 'rider_cancel_ride', 'rideId': cleanId},
    );
  }

  static Future<Map<String, dynamic>> riderRideTracking(String rideId) async {
    final result = await _execute(
      functionId: 'rydgo-driver-apply',
      body: {'action': 'rider_ride_tracking', 'rideId': rideId},
    );
    final ride = result['ride'];
    return ride is Map ? Map<String, dynamic>.from(ride) : <String, dynamic>{};
  }

  static Future<Map<String, dynamic>> updateRideStatus({
    required String rideId,
    required String status,
  }) async {
    return _execute(
      functionId: 'rydgo-driver-apply',
      body: {'action': 'ride_status_update', 'rideId': rideId, 'status': status},
    );
  }

  static Future<Map<String, dynamic>> listDriverApplications() async {
    return _execute(
      functionId: 'rydgo-driver-apply',
      body: {'action': 'admin_list'},
    );
  }

  static Future<Map<String, dynamic>> reviewDriverApplication({
    required String driverUserId,
    required String decision,
  }) async {
    return _execute(
      functionId: 'rydgo-driver-apply',
      body: {
        'action': 'admin_review',
        'driverUserId': driverUserId,
        'decision': decision,
      },
    );
  }

  static Future<Map<String, dynamic>> _execute({
    required String functionId,
    required Map<String, dynamic> body,
  }) async {
    // Function runtimes do not automatically receive the user's session JWT.
    // Create a short-lived JWT from the authenticated account and forward it.
    final jwt = await RydgoBackend.account.createJWT();
    final result = await _functions.createExecution(
      functionId: functionId,
      body: jsonEncode(body),
      xasync: false,
      path: '/',
      method: enums.ExecutionMethod.pOST,
      headers: {'x-appwrite-user-jwt': jwt.jwt},
    );
    return _decode(result.responseBody, result.responseStatusCode);
  }

  static Map<String, dynamic> _decode(String body, int statusCode) {
    final decoded = body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(body) as Map<String, dynamic>;
    if (statusCode < 200 || statusCode >= 300 || decoded['ok'] != true) {
      throw Exception(
        decoded['message'] ?? 'Server request failed ($statusCode)',
      );
    }
    return decoded;
  }
}
