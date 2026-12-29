import 'package:appwrite/appwrite.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'appwrite_config.dart';

/// Uploads driver documents into a private bucket.
/// Each file is readable/writable only by the authenticated owner.
/// This does not approve or verify a driver.
class DriverDocumentsPage extends StatefulWidget {
  const DriverDocumentsPage({super.key});

  @override
  State<DriverDocumentsPage> createState() => _DriverDocumentsPageState();
}

class _DriverDocumentsPageState extends State<DriverDocumentsPage> {
  static const _bucketId = 'driver-verification';
  bool _busy = false;
  final Map<String, String> _uploaded = {};

  Future<void> _pickAndUpload(String documentLabel) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final selection = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
        withData: true,
        allowMultiple: false,
      );
      if (selection == null || selection.files.isEmpty) return;

      final picked = selection.files.single;
      final bytes = picked.bytes;
      if (bytes == null || bytes.isEmpty) {
        throw StateError('Could not read the selected file. Please choose it again.');
      }
      if (bytes.length > 10 * 1024 * 1024) {
        throw StateError('File must be 10 MB or smaller.');
      }

      final user = await RydgoBackend.account.get();
      final fileId = ID.unique();
      await Storage(RydgoBackend.client).createFile(
        bucketId: _bucketId,
        fileId: fileId,
        file: InputFile.fromBytes(bytes: bytes, filename: picked.name),
        permissions: [
          Permission.read(Role.user(user.$id)),
          Permission.write(Role.user(user.$id)),
        ],
      );

      if (!mounted) return;
      setState(() => _uploaded[documentLabel] = fileId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$documentLabel uploaded privately. It is not yet verified.')),
      );
    } on AppwriteException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Upload failed. Check private bucket access.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Bad state: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _documentTile(String label, IconData icon) {
    final fileId = _uploaded[label];
    return Card(
      child: ListTile(
        leading: Icon(icon, color: const Color(0xFF5B43D6)),
        title: Text(label),
        subtitle: Text(fileId == null ? 'PDF, JPG or PNG • max 10 MB' : 'Uploaded privately • pending review'),
        trailing: fileId == null
            ? const Icon(Icons.upload_file)
            : const Icon(Icons.lock_outline, color: Colors.green),
        onTap: _busy ? null : () => _pickAndUpload(label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Driver documents')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Icon(Icons.folder_shared_outlined, size: 54, color: Color(0xFF5B43D6)),
        const SizedBox(height: 12),
        const Text('Upload verification documents',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        const Text(
          'Files are uploaded to private RYDGO storage with owner-only access. '
          'An upload does not mean your identity or vehicle has been verified. '
          'Do not upload documents unless you are comfortable submitting them for review.',
        ),
        const SizedBox(height: 18),
        _documentTile('Driving licence', Icons.badge_outlined),
        _documentTile('Vehicle registration certificate', Icons.directions_car_outlined),
        _documentTile('Insurance certificate', Icons.shield_outlined),
        _documentTile('Profile photo', Icons.person_outline),
        if (_busy) const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
        const SizedBox(height: 12),
        const Text(
          'Status: documents are not reviewed automatically. Admin verification workflow is still under development.',
          style: TextStyle(color: Colors.black54, fontSize: 12),
        ),
      ],
    ),
  );
}
