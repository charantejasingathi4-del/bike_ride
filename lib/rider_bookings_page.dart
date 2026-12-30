import 'package:flutter/material.dart';
import 'rydgo_function_service.dart';
import 'rider_ride_tracking_page.dart';

class RiderBookingsPage extends StatefulWidget {
  const RiderBookingsPage({super.key});
  @override
  State<RiderBookingsPage> createState() => _RiderBookingsPageState();
}

class _RiderBookingsPageState extends State<RiderBookingsPage> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _rides = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final rides = await RydgoFunctionService.riderMyRides();
      if (mounted) setState(() { _rides = rides; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _cancel(String rideId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel this booking?'),
        content: const Text('You can cancel only while the booking is waiting for a driver.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep booking')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Cancel ride')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await RydgoFunctionService.cancelRiderRide(rideId);
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Booking cancelled.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My bookings'), actions: [
        IconButton(onPressed: _load, tooltip: 'Refresh bookings', icon: const Icon(Icons.refresh)),
      ]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _load, child: const Text('Try again')),
                ])))
              : _rides.isEmpty
                  ? const Center(child: Text('No bookings yet. Your rides will appear here.'))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _rides.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final ride = _rides[index];
                          final rideId = '${ride['rideId'] ?? ''}';
                          final status = '${ride['status'] ?? 'requested'}';
                          final date = DateTime.tryParse('${ride['createdAt'] ?? ''}')?.toLocal();
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Row(children: [
                                  Expanded(child: Text('${ride['vehicleType'] ?? 'Ride'}'.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold))),
                                  Chip(label: Text(status.toUpperCase())),
                                ]),
                                ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.my_location), title: const Text('Pickup'), subtitle: Text('${ride['pickup'] ?? '—'}')),
                                ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.location_on_outlined), title: const Text('Destination'), subtitle: Text('${ride['destination'] ?? '—'}')),
                                if (date != null) Text('Booked: $date', style: Theme.of(context).textTheme.bodySmall),
                                const SizedBox(height: 8),
                                Wrap(spacing: 8, children: [
                                  OutlinedButton.icon(
                                    onPressed: rideId.isEmpty ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => RiderRideTrackingPage(rideId: rideId))).then((_) => _load()),
                                    icon: const Icon(Icons.route),
                                    label: const Text('Track'),
                                  ),
                                  if (status == 'requested')
                                    TextButton.icon(
                                      onPressed: rideId.isEmpty ? null : () => _cancel(rideId),
                                      icon: const Icon(Icons.close),
                                      label: const Text('Cancel'),
                                    ),
                                ]),
                              ]),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
