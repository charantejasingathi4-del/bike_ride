import 'dart:convert';
import 'package:appwrite/appwrite.dart';
import 'package:appwrite/enums.dart' as enums;
import 'appwrite_config.dart';

/// Calls trusted Appwrite Functions using the current user's authenticated session.
class RydgoFunctionService {
  static final Functions _functions = Functions(RydgoBackend.client);

  static Future<Map<String, dynamic>> provisionProfile({
    required String fullName,
  }) async {
    final result = await _functions.createExecution(
      functionId: 'rydgo-profile-provision',
      body: jsonEncode({'fullName': fullName}),
      xasync: false,
      path: '/',
      method: enums.ExecutionMethod.pOST,
    );
    return _decode(result.responseBody, result.responseStatusCode);
  }

  static Future<Map<String, dynamic>> submitDriverApplication({
    required String vehicleType,
    required String registrationNumber,
    required String model,
  }) async {
    final result = await _functions.createExecution(
      functionId: 'rydgo-driver-apply',
      body: jsonEncode({
        'vehicleType': vehicleType,
        'registrationNumber': registrationNumber,
        'model': model,
      }),
      xasync: false,
      path: '/',
      method: enums.ExecutionMethod.pOST,
    );
    return _decode(result.responseBody, result.responseStatusCode);
  }

  static Future<Map<String, dynamic>> listDriverApplications() async {
    final result = await _functions.createExecution(
      functionId: 'rydgo-driver-apply',
      body: jsonEncode({'action': 'admin_list'}),
      xasync: false,
      path: '/',
      method: enums.ExecutionMethod.pOST,
    );
    return _decode(result.responseBody, result.responseStatusCode);
  }

  static Future<Map<String, dynamic>> reviewDriverApplication({
    required String driverUserId,
    required String decision,
  }) async {
    final result = await _functions.createExecution(
      functionId: 'rydgo-driver-apply',
      body: jsonEncode({
        'action': 'admin_review',
        'driverUserId': driverUserId,
        'decision': decision,
      }),
      xasync: false,
      path: '/',
      method: enums.ExecutionMethod.pOST,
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
