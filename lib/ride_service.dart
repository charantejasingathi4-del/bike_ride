import 'rydgo_function_service.dart';

/// Ride requests are created only through the authenticated server function.
/// Fare calculation and driver dispatch remain disabled until their server
/// implementations and operational configuration are verified.
class RydgoRideService {
  Future<String> requestRide({
    required String riderUserId,
    required String pickup,
    required String destination,
    required String vehicleType,
    required double pickupLatitude,
    required double pickupLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  }) async {
    if (riderUserId.trim().isEmpty) {
      throw ArgumentError('An authenticated rider is required.');
    }
    final cleanPickup = pickup.trim();
    final cleanDestination = destination.trim();
    if (cleanPickup.length < 2 || cleanDestination.length < 2) {
      throw ArgumentError('Pickup and destination are required.');
    }
    const allowed = {'bike', 'auto', 'cab', 'pool', 'ev'};
    if (!allowed.contains(vehicleType)) {
      throw ArgumentError('Unsupported vehicle type.');
    }

    final result = await RydgoFunctionService.requestRide(
      pickup: cleanPickup,
      destination: cleanDestination,
      vehicleType: vehicleType,
      pickupLatitude: pickupLatitude,
      pickupLongitude: pickupLongitude,
      destinationLatitude: destinationLatitude,
      destinationLongitude: destinationLongitude,
    );
    final rideId = result['rideId'];
    if (rideId is! String || rideId.isEmpty) {
      throw StateError('The server did not return a ride ID.');
    }
    return rideId;
  }
}
