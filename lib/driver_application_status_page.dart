import 'package:appwrite/appwrite.dart';
import 'package:flutter/material.dart';
import 'appwrite_config.dart';

/// Lets the signed-in driver view their own application status.
/// Approval is intentionally not editable from this client.
class DriverApplicationStatusPage extends StatefulWidget {
  const DriverApplicationStatusPage({super.key});

  @override
  State<DriverApplicationStatusPage> createState() => _DriverApplicationStatusPageState();
}

class _DriverApplicationStatusPageState extends State<DriverApplicationStatusPage> {
  bool _loading = true;
  String? _status;
  String? _error;
  String? _vehicle;
  String? _registration;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final user = await RydgoBackend.account.get();
      final profile = await RydgoBackend.tables.getRow(
        databaseId: RydgoBackend.databaseId,
        tableId: 'driver_profiles',
        rowId: user.$id,
      );
      final rows = await RydgoBackend.tables.listRows(
        databaseId: RydgoBackend.databaseId,
        tableId: 'vehicles',
        queries: [Query.equal('driver_user_id', [user.$id]), Query.limit(10)],
      );
      final first = rows.rows.isEmpty ? null : rows.rows.first.data;
      if (!mounted) return;
      setState(() {
        _status = (profile.data['verification_status'] ?? 'pending').toString();
        _vehicle = first?['vehicle_type']?.toString();
        _registration = first?['registration_number']?.toString();
      });
    } on AppwriteException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message ?? 'Could not load your application status.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not load status. Check your connection and access permissions.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Color _statusColor(String value) {
    switch (value.toLowerCase()) {
      case 'approved': return Colors.green;
      case 'rejected': return Colors.red;
      default: return Colors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _status ?? 'pending';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver application status'),
        actions: [IconButton(onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh))],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Icon(Icons.fact_check_outlined, size: 58, color: Color(0xFF5B43D6)),
          const SizedBox(height: 12),
          const Text('Your verification status', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          if (_loading) const Center(child: CircularProgressIndicator()),
          if (_error != null) ...[
            Text(_error!, style: const TextStyle(color: Colors.red)),
            OutlinedButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Try again')),
          ],
          if (!_loading && _error == null) ...[
            Card(
              child: ListTile(
                leading: Icon(Icons.circle, color: _statusColor(status)),
                title: Text(status.toUpperCase(), style: TextStyle(fontWeight: FontWeight.bold, color: _statusColor(status))),
                subtitle: const Text('This status is supplied by the RYDGO verification system.'),
              ),
            ),
            if (_vehicle != null) ListTile(title: const Text('Vehicle type'), subtitle: Text(_vehicle!)),
            if (_registration != null) ListTile(title: const Text('Registration number'), subtitle: Text(_registration!)),
            const SizedBox(height: 12),
            Text(
              status.toLowerCase() == 'approved'
                  ? 'Your application is approved. Online driving access still depends on the operational driver system.'
                  : status.toLowerCase() == 'rejected'
                      ? 'Your application was not approved. Contact RYDGO support for next steps.'
                      : 'Your application is awaiting review. You cannot accept rides while verification is pending.',
            ),
          ],
        ],
      ),
    );
  }
}
