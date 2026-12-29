import 'package:appwrite/appwrite.dart';
import 'package:flutter/material.dart';
import 'appwrite_config.dart';
import 'driver_documents_page.dart';
import 'driver_application_status_page.dart';

class DriverOnboardingPage extends StatefulWidget {
  const DriverOnboardingPage({super.key});
  @override
  State<DriverOnboardingPage> createState() => _DriverOnboardingPageState();
}

class _DriverOnboardingPageState extends State<DriverOnboardingPage> {
  final _vehicleNumber = TextEditingController();
  final _model = TextEditingController();
  String _vehicleType = 'bike';
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _vehicleNumber.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_vehicleNumber.text.trim().isEmpty) {
      setState(() => _message = 'Enter your vehicle registration number.');
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      final user = await RydgoBackend.account.get();
      await RydgoBackend.tables.createRow(
        databaseId: RydgoBackend.databaseId,
        tableId: 'driver_profiles',
        rowId: user.$id,
        data: {
          'user_id': user.$id,
          'verification_status': 'pending',
          'is_online': false,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        },
      );
      await RydgoBackend.tables.createRow(
        databaseId: RydgoBackend.databaseId,
        tableId: 'vehicles',
        rowId: ID.unique(),
        data: {
          'driver_user_id': user.$id,
          'vehicle_type': _vehicleType,
          'registration_number': _vehicleNumber.text.trim().toUpperCase(),
          'model': _model.text.trim(),
          'verification_status': 'pending',
        },
      );
      if (!mounted) return;
      setState(() => _message = 'Application submitted. Your driver account is pending verification. Do not accept rides until approved.');
    } on AppwriteException catch (e) {
      if (!mounted) return;
      setState(() => _message = e.message ?? 'Submission failed. Check Appwrite table permissions and required fields.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'Could not submit. Check your connection and backend permissions.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Driver onboarding')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const Icon(Icons.delivery_dining, size: 58, color: Color(0xFF5B43D6)),
      const SizedBox(height: 12),
      const Text('Apply to drive with RYDGO', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      const Text('Submit your vehicle details for review. This form does not verify identity or documents. Admin approval is required before driving.'),
      const SizedBox(height: 20),
      DropdownButtonFormField<String>(
        value: _vehicleType,
        decoration: const InputDecoration(labelText: 'Vehicle type', border: OutlineInputBorder()),
        items: const [
          DropdownMenuItem(value: 'bike', child: Text('Bike')),
          DropdownMenuItem(value: 'auto', child: Text('Auto')),
          DropdownMenuItem(value: 'cab', child: Text('Cab')),
          DropdownMenuItem(value: 'ev', child: Text('Electric vehicle')),
        ],
        onChanged: _busy ? null : (v) => setState(() => _vehicleType = v ?? 'bike'),
      ),
      const SizedBox(height: 12),
      TextField(controller: _vehicleNumber, textCapitalization: TextCapitalization.characters,
        decoration: const InputDecoration(labelText: 'Vehicle registration number', hintText: 'TS00AB1234', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      TextField(controller: _model, decoration: const InputDecoration(labelText: 'Vehicle make / model', border: OutlineInputBorder())),
      const SizedBox(height: 18),
      FilledButton(onPressed: _busy ? null : _submit,
        child: _busy ? const CircularProgressIndicator() : const Text('Submit driver application')),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: _busy ? null : () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const DriverDocumentsPage()),
        ),
        icon: const Icon(Icons.upload_file),
        label: const Text('Upload verification documents'),
      ),
      OutlinedButton.icon(
        onPressed: _busy ? null : () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const DriverApplicationStatusPage()),
        ),
        icon: const Icon(Icons.fact_check_outlined),
        label: const Text('Check application status'),
      ),
      if (_message != null) ...[
        const SizedBox(height: 14),
        Text(_message!, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    ]),
  );
}
