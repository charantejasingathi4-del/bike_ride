import 'package:flutter/material.dart';
import 'rydgo_function_service.dart';

/// Owner review UI. The trusted Appwrite function remains the authorization
/// boundary and must enforce the server-side owner allowlist.
class OwnerDashboardPage extends StatefulWidget {
  const OwnerDashboardPage({super.key});

  @override
  State<OwnerDashboardPage> createState() => _OwnerDashboardPageState();
}

class _OwnerDashboardPageState extends State<OwnerDashboardPage> {
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _applications = [];

  @override
  void initState() {
    super.initState();
    _loadApplications();
  }

  Future<void> _loadApplications() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await RydgoFunctionService.listDriverApplications();
      final raw = result['applications'] ?? result['rows'] ?? result['data'] ?? [];
      if (raw is! List) {
        throw const FormatException('Unexpected response from the review service.');
      }
      final items = raw
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      if (!mounted) return;
      setState(() => _applications = items);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _review(Map<String, dynamic> application, String decision) async {
    final userId = (application['userId'] ??
            application['driver_user_id'] ??
            application['driverUserId'] ??
            '')
        .toString();
    if (userId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Application is missing its driver ID.')),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      await RydgoFunctionService.reviewDriverApplication(
        driverUserId: userId,
        decision: decision,
      );
      if (!mounted) return;
      setState(() => _loading = false);
      await _loadApplications();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Application $decision request completed.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('RYDGO Owner Console'),
          actions: [
            IconButton(
              tooltip: 'Refresh applications',
              onPressed: _loading ? null : _loadApplications,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text('Driver verification',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    SizedBox(height: 6),
                    Text(
                      'Review applications only after checking original documents and vehicle details. Approval must be enforced by the trusted Appwrite function.',
                    ),
                  ],
                ),
              ),
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_error != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Owner review service unavailable',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Text(_error!),
                      const SizedBox(height: 8),
                      const Text(
                        'The driver function must be deployed and server-side owner authorization configured.',
                      ),
                      TextButton.icon(
                        onPressed: _loading ? null : _loadApplications,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Try again'),
                      ),
                    ],
                  ),
                ),
              ),
            if (!_loading && _error == null && _applications.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No pending applications were returned. This is not proof that verification is fully configured.',
                ),
              ),
            ..._applications.map((application) {
              final driver = (application['fullName'] ??
                      application['name'] ??
                      application['driver_user_id'] ??
                      application['userId'] ??
                      'Driver application')
                  .toString();
              final vehicle = (application['vehicle_type'] ??
                      application['vehicleType'] ??
                      'Vehicle not specified')
                  .toString();
              final registration = (application['registration_number'] ??
                      application['registrationNumber'] ??
                      'Registration not specified')
                  .toString();
              final status = (application['verification_status'] ??
                      application['status'] ??
                      'pending')
                  .toString();
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(driver,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 4),
                      Text('$vehicle • $registration'),
                      Text('Status: $status'),
                      if (status.toLowerCase() == 'pending') ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton(
                              onPressed: _loading
                                  ? null
                                  : () => _review(application, 'approved'),
                              child: const Text('Approve'),
                            ),
                            OutlinedButton(
                              onPressed: _loading
                                  ? null
                                  : () => _review(application, 'rejected'),
                              child: const Text('Reject'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      );
}
