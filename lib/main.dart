import 'package:flutter/material.dart';
import 'appwrite_config.dart';
import 'auth_page.dart';
import 'ride_service.dart';
import 'driver_onboarding_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Initializes the public Appwrite client. No secret key is embedded.
  RydgoBackend.client;
  runApp(const RydgoApp());
}

class RydgoApp extends StatelessWidget {
  const RydgoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RYDGO',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF5B43D6), brightness: Brightness.light),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF7F7FB),
      ),
      home: const AuthPage(),
    );
  }
}

class RoleHomePage extends StatefulWidget {
  const RoleHomePage({super.key});
  @override
  State<RoleHomePage> createState() => _RoleHomePageState();
}

class _RoleHomePageState extends State<RoleHomePage> {
  String language = 'English';
  String role = 'Rider';
  String vehicle = 'Bike';
  bool bookingBusy = false;

  Future<void> _requestRide() async {
    if (pickup.text.trim().isEmpty || destination.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter pickup and destination first.')));
      return;
    }
    setState(() => bookingBusy = true);
    try {
      final user = await RydgoBackend.account.get();
      final rideId = await RydgoRideService().requestRide(
        riderUserId: user.$id,
        pickup: pickup.text,
        destination: destination.text,
        vehicleType: vehicle.toLowerCase(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ride request created: $rideId. Driver matching is not active yet.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ride request could not be saved. Backend permissions or connection need configuration.')));
    } finally {
      if (mounted) setState(() => bookingBusy = false);
    }
  }
  final pickup = TextEditingController();
  final destination = TextEditingController();

  @override
  void dispose() {
    pickup.dispose();
    destination.dispose();
    super.dispose();
  }

  int get fare => vehicle == 'Bike' ? 49 : vehicle == 'Auto' ? 79 : vehicle == 'Cab' ? 139 : 59;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('RYDGO', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Language',
            initialValue: language,
            onSelected: (v) => setState(() => language = v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'English', child: Text('English')),
              PopupMenuItem(value: 'తెలుగు', child: Text('తెలుగు')),
              PopupMenuItem(value: 'हिन्दी', child: Text('हिन्दी')),
            ],
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Center(child: Text(language))),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF342078), Color(0xFF7659E8)]),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Your city. Your ride.', style: TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.bold)),
                SizedBox(height: 8),
                Text('Move smarter with RYDGO.', style: TextStyle(color: Colors.white70)),
              ]),
            ),
            const SizedBox(height: 18),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'Rider', label: Text('Rider'), icon: Icon(Icons.person)),
                ButtonSegment(value: 'Driver', label: Text('Driver'), icon: Icon(Icons.directions_car)),
              ],
              selected: {role},
              onSelectionChanged: (s) => setState(() => role = s.first),
            ),
            const SizedBox(height: 18),
            if (role == 'Rider') ...[
              const Text('Where are you going?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              TextField(controller: pickup, decoration: const InputDecoration(prefixIcon: Icon(Icons.my_location), labelText: 'Pickup location', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: destination, decoration: const InputDecoration(prefixIcon: Icon(Icons.location_on_outlined), labelText: 'Destination', border: OutlineInputBorder())),
              const SizedBox(height: 16),
              const Text('Choose your ride', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, children: [
                for (final v in ['Bike', 'Auto', 'Cab', 'Pool'])
                  ChoiceChip(label: Text(v), selected: vehicle == v, onSelected: (_) => setState(() => vehicle = v)),
              ]),
              Card(child: ListTile(leading: const Icon(Icons.currency_rupee), title: const Text('Indicative starting fare'), subtitle: const Text('Demo estimate only; final pricing is not connected.'), trailing: Text('₹$fare+', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)))),
              FilledButton.icon(
                onPressed: bookingBusy ? null : _requestRide,
                icon: bookingBusy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.search), label: Text(bookingBusy ? 'Sending request...' : 'Request a ride'),
              ),
            ] else ...[
              const Text('Driver workspace', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Card(child: ListTile(leading: const Icon(Icons.verified_user_outlined), title: const Text('Driver onboarding'), subtitle: const Text('Submit vehicle details for manual review.'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DriverOnboardingPage())))),
              const Card(child: ListTile(leading: Icon(Icons.toggle_on_outlined), title: Text('Go online'), subtitle: Text('Live driver availability is not enabled yet.'))),
            ],
            const SizedBox(height: 16),
            const Text('Built for safer, smarter travel', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Wrap(spacing: 8, runSpacing: 8, children: [
              _FeatureChip(icon: Icons.shield_outlined, label: 'Safety tools'),
              _FeatureChip(icon: Icons.route, label: 'Smart matching'),
              _FeatureChip(icon: Icons.groups_2_outlined, label: 'Ride pooling'),
              _FeatureChip(icon: Icons.card_membership, label: 'Travel passes'),
            ]),
            const SizedBox(height: 18),
            const Text('Development build • Driver matching and payments are not enabled', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  const _FeatureChip({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Chip(avatar: Icon(icon, size: 18), label: Text(label));
}
