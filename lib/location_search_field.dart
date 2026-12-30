import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Hyderabad-biased, search-as-you-type place picker powered by OpenStreetMap Photon.
class LocationSelection {
  const LocationSelection({required this.label, required this.latitude, required this.longitude});
  final String label;
  final double latitude;
  final double longitude;
}

class LocationSearchField extends StatelessWidget {
  const LocationSearchField({
    super.key,
    required this.controller,
    required this.label,
    required this.icon,
    this.onLocationSelected,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final ValueChanged<LocationSelection>? onLocationSelected;

  static const _purple = Color(0xFF5B43D6);

  Future<void> _openPicker(BuildContext context) async {
    final selected = await showModalBottomSheet<LocationSelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (_) => const _LocationPickerSheet(),
    );
    if (selected != null) {
      controller.text = selected.label;
      onLocationSelected?.call(selected);
    }
  }

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: () => _openPicker(context),
    child: IgnorePointer(
      child: TextField(
        controller: controller,
        readOnly: true,
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: _purple),
          labelText: label,
          hintText: 'Search area, landmark or address',
          suffixIcon: const Icon(Icons.search),
          border: const OutlineInputBorder(),
        ),
      ),
    ),
  );
}

class _LocationPickerSheet extends StatefulWidget {
  const _LocationPickerSheet();

  @override
  State<_LocationPickerSheet> createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<_LocationPickerSheet> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<_Place> _places = [];
  bool _loading = false;
  String? _error;

  // Hitech City / Madhapur area used only to rank nearby Hyderabad results first.
  static const double _hydLat = 17.4435;
  static const double _hydLon = 78.3772;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < 2) {
      setState(() { _places = []; _error = null; _loading = false; });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () => _find(value.trim()));
  }

  Future<void> _find(String query) async {
    setState(() { _loading = true; _error = null; });
    try {
      final uri = Uri.https('photon.komoot.io', '/api/', {
        'q': query,
        'lat': '$_hydLat',
        'lon': '$_hydLon',
        'limit': '12',
        'lang': 'en',
      });
      final response = await http.get(uri, headers: {'User-Agent': 'RYDGO-Ride-App/1.0'});
      if (response.statusCode != 200) throw Exception('Location search unavailable');
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final features = (json['features'] as List<dynamic>? ?? []);
      final found = features.map((item) => _Place.fromJson(item as Map<String, dynamic>)).toList();
      if (!mounted) return;
      setState(() { _places = found; _loading = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _loading = false; _error = 'Could not search locations. Check your internet and try again.'; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 16, 18, 18 + bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * .72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Expanded(child: Text('Choose a location', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
            ]),
            TextField(
              controller: _search,
              autofocus: true,
              onChanged: _onChanged,
              decoration: InputDecoration(
                hintText: 'Try Hitech City, Gachibowli, Secunderabad...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.text.isEmpty ? null : IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () { _search.clear(); _onChanged(''); },
                ),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            const Row(children: [
              Icon(Icons.location_city, size: 17, color: Color(0xFF5B43D6)),
              SizedBox(width: 6),
              Text('Search across Hyderabad and nearby areas', style: TextStyle(color: Colors.black54, fontSize: 12)),
            ]),
            const SizedBox(height: 8),
            Expanded(
              child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                  ? Center(child: Text(_error!, textAlign: TextAlign.center))
                  : _places.isEmpty
                    ? const Center(child: Text('Type an area, street, landmark, office or college.'))
                    : ListView.separated(
                        itemCount: _places.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final place = _places[index];
                          return ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: Color(0xFFF0EDFF),
                              child: Icon(Icons.place_outlined, color: Color(0xFF5B43D6)),
                            ),
                            title: Text(place.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(place.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
                            onTap: () => Navigator.pop(context, LocationSelection(label: place.fullLabel, latitude: place.latitude, longitude: place.longitude)),
                          );
                        },
                      ),
            ),
            const Text('Location results by OpenStreetMap data • Internet required', style: TextStyle(fontSize: 11, color: Colors.black45)),
          ],
        ),
      ),
    );
  }
}

class _Place {
  const _Place({required this.title, required this.subtitle, required this.fullLabel, required this.latitude, required this.longitude});

  final String title;
  final String subtitle;
  final String fullLabel;
  final double latitude;
  final double longitude;

  factory _Place.fromJson(Map<String, dynamic> feature) {
    final props = feature['properties'] as Map<String, dynamic>? ?? {};
    final geometry = feature['geometry'] as Map<String, dynamic>? ?? {};
    final coordinates = geometry['coordinates'] as List<dynamic>? ?? const [];
    if (coordinates.length < 2) throw const FormatException('Place coordinates are missing');
    final longitude = (coordinates[0] as num).toDouble();
    final latitude = (coordinates[1] as num).toDouble();
    if (!latitude.isFinite || latitude < -90 || latitude > 90 || !longitude.isFinite || longitude < -180 || longitude > 180) {
      throw const FormatException('Place coordinates are invalid');
    }
    final name = (props['name'] ?? props['street'] ?? props['district'] ?? 'Selected location').toString();
    final parts = <String>[];
    for (final key in ['street', 'district', 'city', 'state', 'postcode', 'country']) {
      final value = props[key]?.toString();
      if (value != null && value.isNotEmpty && value != name && !parts.contains(value)) parts.add(value);
    }
    final subtitle = parts.join(', ');
    return _Place(title: name, subtitle: subtitle, fullLabel: [name, ...parts].join(', '), latitude: latitude, longitude: longitude);
  }
}
