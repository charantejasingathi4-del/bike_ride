import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'rydgo_function_service.dart';

class DriverRideFeedPage extends StatefulWidget {
  const DriverRideFeedPage({super.key});

  @override
  State<DriverRideFeedPage> createState() => _DriverRideFeedPageState();
}

class _DriverRideFeedPageState extends State<DriverRideFeedPage> {
  @override
  void initState() {
    super.initState();
    _pollTimer = Timer.periodic(const Duration(seconds: 10), (_) { if (_online && !_loading) _refresh(); });
  }
  bool _online = false;
  Timer? _pollTimer;
  List<Map<String, dynamic>> _activeRides = const [];
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _rides = const [];
  StreamSubscription<Position>? _positionSubscription;
  String _locationStatus = 'Location sharing is off';

  Future<void> _setOnline(bool value) async {
    setState(() { _loading = true; _error = null; });
    try {
      await RydgoFunctionService.setDriverOnline(value);
      if (!mounted) return;
      setState(() => _online = value);
      if (value) {
        await _startLocationSharing();
        await _refresh();
      } else {
        await _stopLocationSharing();
        if (mounted) setState(() { _rides = const []; _activeRides = const []; _locationStatus = 'Location sharing is off'; });
      }
    } catch (e) {
      if (value) {
        await _stopLocationSharing();
        try { await RydgoFunctionService.setDriverOnline(false); } catch (_) {}
        if (mounted) setState(() => _online = false);
      }
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _startLocationSharing() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      if (mounted) setState(() => _locationStatus = 'Location permission not granted');
      throw Exception('Allow location access to share your position while online.');
    }
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) throw Exception('Turn on device location to go online.');
    await _positionSubscription?.cancel();
    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 25,
      ),
    ).listen((position) async {
      try {
        await RydgoFunctionService.updateDriverLocation(
          latitude: position.latitude,
          longitude: position.longitude,
          accuracy: position.accuracy,
          heading: position.heading.isFinite ? position.heading.clamp(0, 359.9).toDouble() : 0.0,
          speed: position.speed.isFinite ? position.speed : 0,
        );
        if (mounted) setState(() => _locationStatus = 'Live location sharing active');
      } catch (e) {
        if (mounted) setState(() => _locationStatus = 'Location update failed: $e');
      }
    }, onError: (Object error) {
      if (mounted) setState(() => _locationStatus = 'Location stream error: $error');
    });
    if (mounted) setState(() => _locationStatus = 'Waiting for GPS fix…');
  }

  Future<void> _stopLocationSharing() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!_online) return;
    setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([RydgoFunctionService.availableDriverRides(), RydgoFunctionService.myActiveDriverRides()]);
      if (mounted) setState(() { _rides = results[0]; _activeRides = results[1]; });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _transition(String rideId, String status) async {
    setState(() { _loading = true; _error = null; });
    try {
      await RydgoFunctionService.updateRideStatus(rideId: rideId, status: status);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ride $status successfully.')));
      await _refresh();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Driver ride requests'), actions: [
        IconButton(onPressed: _loading ? null : _refresh, icon: const Icon(Icons.refresh), tooltip: 'Refresh rides'),
      ]),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(child: SwitchListTile(
              value: _online,
              onChanged: _loading ? null : _setOnline,
              title: Text(_online ? 'You are online' : 'You are offline'),
              subtitle: const Text('Only approved drivers with approved vehicles can receive eligible requests.'),
              secondary: const Icon(Icons.power_settings_new),
            )),
            Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(_locationStatus, style: Theme.of(context).textTheme.bodySmall)),
            if (_error != null) Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
            if (_loading) const LinearProgressIndicator(),
            const SizedBox(height: 12),
            if (_activeRides.isNotEmpty) ...[
              const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Your assigned rides', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
              for (final ride in _activeRides)
                Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${ride['vehicleType'] ?? 'Ride'} • ${ride['status'] ?? ''}'.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.my_location), title: Text('${ride['pickup'] ?? 'Pickup'}')),
                  ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.location_on_outlined), title: Text('${ride['destination'] ?? 'Destination'}')),
                  Align(alignment: Alignment.centerRight, child: FilledButton(
                    onPressed: _loading ? null : () => _transition('${ride['rideId']}', ride['status'] == 'accepted' ? 'started' : 'completed'),
                    child: Text(ride['status'] == 'accepted' ? 'Start trip' : 'Complete trip'),
                  )),
                ]))),
            ],
            if (_rides.isNotEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('New ride requests', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
            if (_rides.isEmpty && !_loading && _activeRides.isEmpty)
              const Card(child: Padding(padding: EdgeInsets.all(20), child: Text('No eligible ride requests right now. Pull refresh to check again.'))),
            for (final ride in _rides)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${ride['vehicleType'] ?? 'Ride'}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.my_location), title: Text('${ride['pickup'] ?? 'Pickup'}')),
                    ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.location_on_outlined), title: Text('${ride['destination'] ?? 'Destination'}')),
                    if (ride['estimatedFare'] != null) Text('Estimated fare: ₹${ride['estimatedFare']}'),
                    Align(alignment: Alignment.centerRight, child: FilledButton(
                      onPressed: _loading ? null : () => _transition('${ride['rideId']}', 'accepted'),
                      child: const Text('Accept ride'),
                    )),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
