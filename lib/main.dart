import 'package:flutter/material.dart';
import 'appwrite_config.dart';
import 'auth_page.dart';
import 'driver_onboarding_page.dart';
import 'location_search_field.dart';
import 'driver_ride_feed_page.dart';
import 'rider_ride_tracking_page.dart';
import 'rider_bookings_page.dart';
import 'rydgo_function_service.dart';
import 'owner_dashboard_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
  final pickup = TextEditingController();
  final destination = TextEditingController();
  LocationSelection? pickupSelection;
  LocationSelection? destinationSelection;

  Future<void> _requestRide() async {
    if (pickup.text.trim().isEmpty || destination.text.trim().isEmpty || pickupSelection == null || destinationSelection == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Choose pickup and destination first.')));
      return;
    }
    setState(() => bookingBusy = true);
    try {
      final result = await RydgoFunctionService.requestRide(
        pickup: pickup.text.trim(),
        destination: destination.text.trim(),
        vehicleType: vehicle.toLowerCase(),
        pickupLatitude: pickupSelection!.latitude,
        pickupLongitude: pickupSelection!.longitude,
        destinationLatitude: destinationSelection!.latitude,
        destinationLongitude: destinationSelection!.longitude,
      );
      final rideId = '${result['rideId'] ?? ''}';
      if (!mounted) return;
      if (rideId.isEmpty) throw Exception('Ride request was not confirmed by the server.');
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => RiderRideTrackingPage(rideId: rideId)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ride request could not be saved. Backend permissions or connection need configuration.')));
    } finally {
      if (mounted) setState(() => bookingBusy = false);
    }
  }

  void _swapLocations() {
    final oldPickup = pickup.text;
    pickup.text = destination.text;
    destination.text = oldPickup;
    final oldSelection = pickupSelection;
    pickupSelection = destinationSelection;
    destinationSelection = oldSelection;
  }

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
              LocationSearchField(controller: pickup, label: 'Pickup location', icon: Icons.my_location, onLocationSelected: (value) => setState(() => pickupSelection = value)),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(onPressed: _swapLocations, icon: const Icon(Icons.swap_vert), label: const Text('Swap pickup & destination')),
              ),
              LocationSearchField(controller: destination, label: 'Where to?', icon: Icons.location_on_outlined, onLocationSelected: (value) => setState(() => destinationSelection = value)),
              Card(child: ListTile(
                leading: const Icon(Icons.receipt_long_outlined),
                title: const Text('My bookings'),
                subtitle: const Text('View ride history, track and cancel pending requests.'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RiderBookingsPage())),
              )),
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
                icon: bookingBusy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.search),
                label: Text(bookingBusy ? 'Sending request...' : 'Request a ride'),
              ),
            ] else ...[
              const Text('Driver workspace', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Card(child: ListTile(leading: const Icon(Icons.verified_user_outlined), title: const Text('Driver onboarding'), subtitle: const Text('Submit vehicle details for manual review.'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DriverOnboardingPage())))),
              Card(child: ListTile(leading: const Icon(Icons.local_taxi_outlined), title: const Text('Driver ride requests'), subtitle: const Text('Go online and view eligible ride requests.'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DriverRideFeedPage())))),
            ],
            const SizedBox(height: 12),
            Card(child: ListTile(
              leading: const Icon(Icons.admin_panel_settings_outlined),
              title: const Text('Owner console'),
              subtitle: const Text('Restricted driver verification and review.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OwnerDashboardPage())),
            )),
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
