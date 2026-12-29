import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'rydgo_function_service.dart';

class RiderRideTrackingPage extends StatefulWidget {
  const RiderRideTrackingPage({super.key, required this.rideId});
  final String rideId;
  @override State<RiderRideTrackingPage> createState() => _RiderRideTrackingPageState();
}

class _RiderRideTrackingPageState extends State<RiderRideTrackingPage> {
  Timer? _timer;
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _ride = const {};
  GoogleMapController? _mapController;
  @override void initState() { super.initState(); _refresh(); _timer = Timer.periodic(const Duration(seconds: 5), (_) => _refresh()); }
  Future<void> _refresh() async {
    try {
      final ride = await RydgoFunctionService.riderRideTracking(widget.rideId);
      if (mounted) {
        setState(() { _ride = ride; _error = null; _loading = false; });
        final location = ride['driverLocation'];
        if (location is Map) {
          final lat = double.tryParse('${location['latitude']}');
          final lng = double.tryParse('${location['longitude']}');
          if (lat != null && lng != null && lat.isFinite && lng.isFinite && lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180) {
            await _mapController?.animateCamera(CameraUpdate.newLatLng(LatLng(lat, lng)));
          }
        }
      }
      if (ride['status'] == 'completed' || ride['status'] == 'cancelled') _timer?.cancel();
    } catch (e) { if (mounted) setState(() { _error = e.toString(); _loading = false; }); }
  }
  @override void dispose() { _timer?.cancel(); super.dispose(); }
  @override Widget build(BuildContext context) {
    final location = _ride['driverLocation'];
    final gps = location is Map ? Map<String, dynamic>.from(location) : null;
    final latitude = gps == null ? null : double.tryParse('${gps['latitude']}');
    final longitude = gps == null ? null : double.tryParse('${gps['longitude']}');
    final hasCoordinates = latitude != null && longitude != null &&
        latitude.isFinite && longitude.isFinite &&
        latitude >= -90 && latitude <= 90 && longitude >= -180 && longitude <= 180;
    final status = '${_ride['status'] ?? 'requested'}';
    final steps = ['requested', 'accepted', 'started', 'completed'];
    final activeIndex = steps.indexOf(status);
    return Scaffold(appBar: AppBar(title: const Text('Your RYDGO trip')), body: ListView(padding: const EdgeInsets.all(18), children: [
      Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Trip status', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(status.toUpperCase(), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 14),
        for (var i = 0; i < steps.length; i++) ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Icon(i <= activeIndex ? Icons.check_circle : Icons.radio_button_unchecked, color: i <= activeIndex ? Colors.green : Colors.grey), title: Text(steps[i][0].toUpperCase() + steps[i].substring(1))),
      ]))),
      Card(child: Column(children: [
        ListTile(leading: const Icon(Icons.my_location), title: const Text('Pickup'), subtitle: Text('${_ride['pickup'] ?? 'Loading…'}')),
        ListTile(leading: const Icon(Icons.location_on_outlined), title: const Text('Destination'), subtitle: Text('${_ride['destination'] ?? 'Loading…'}')),
      ])),
      Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Driver location', style: TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 8),
        if (!hasCoordinates)
          const Text('Waiting for driver assignment and a fresh GPS update.')
        else ...[
          SizedBox(
            height: 260,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: GoogleMap(
                onMapCreated: (controller) => _mapController = controller,
                initialCameraPosition: CameraPosition(
                  target: LatLng(latitude, longitude),
                  zoom: 15,
                ),
                markers: {
                  Marker(
                    markerId: const MarkerId('rydgo-driver'),
                    position: LatLng(latitude, longitude),
                    infoWindow: const InfoWindow(title: 'Your driver'),
                  ),
                },
                myLocationButtonEnabled: false,
                zoomControlsEnabled: true,
                mapToolbarEnabled: false,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text('GPS accuracy: ${gps?['accuracy'] ?? '—'} m'),
          Text('Last update: ${_ride['locationUpdatedAt']}'),
        ],
        const SizedBox(height: 8), const Text('Driver position refreshes every 5 seconds. Google Maps API key configuration is required to display the map.', style: TextStyle(fontSize: 12)),
      ]))),
      if (_loading) const LinearProgressIndicator(),
      if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      OutlinedButton.icon(onPressed: _refresh, icon: const Icon(Icons.refresh), label: const Text('Refresh trip')),
    ]));
  }
}