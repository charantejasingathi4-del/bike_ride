import 'package:appwrite/appwrite.dart';
import 'appwrite_config.dart';

/// Client-side ride data access. Table permissions must be configured before
/// enabling this for real users. Fare and dispatch decisions must be server-side.
class RydgoRideService {
  static const ridesTableId = 'rides';

  Future<String> requestRide({
    required String riderUserId,
    required String pickup,
    required String destination,
    required String vehicleType,
  }) async {
    final cleanPickup = pickup.trim();
    final cleanDestination = destination.trim();
    if (cleanPickup.isEmpty || cleanDestination.isEmpty) {
      throw ArgumentError('Pickup and destination are required.');
    }
    const allowed = {'bike', 'auto', 'cab', 'pool', 'ev'};
    if (!allowed.contains(vehicleType)) {
      throw ArgumentError('Unsupported vehicle type.');
    }

    // This is a request record only. A trusted server must calculate the fare,
    // validate the rider identity, assign a verified driver and update status.
    final row = await RydgoBackend.tables.createRow(
      databaseId: RydgoBackend.databaseId,
      tableId: ridesTableId,
      rowId: ID.unique(),
      data: {
        'rider_user_id': riderUserId,
        'pickup_label': cleanPickup,
        'drop_label': cleanDestination,
        'vehicle_type': vehicleType,
        'status': 'requested',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
    return row.$id;
  }

  Future<List<Map<String, dynamic>>> getMyRides(String riderUserId) async {
    final result = await RydgoBackend.tables.listRows(
      databaseId: RydgoBackend.databaseId,
      tableId: ridesTableId,
      queries: [Query.equal('rider_user_id', riderUserId), Query.orderDesc('created_at')],
    );
    return result.rows.map((row) => row.data).toList();
  }
}
