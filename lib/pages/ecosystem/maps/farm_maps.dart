import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '/backend/services/api_service.dart';
import '/pages/business/ops/ops_ui.dart';
import '../ecosystem_logic.dart';
import '../partner_location.dart';

/// What the server allows the app to draw. Only a public (pk.) Mapbox token
/// ever reaches the app; the secret token stays on the server.
class FarmMapsConfig {
  const FarmMapsConfig({
    required this.enabled,
    this.publicToken,
    this.tileUrl,
    this.attribution = '© Mapbox © OpenStreetMap',
  });

  final bool enabled;
  final String? publicToken;
  final String? tileUrl;
  final String attribution;

  static const off = FarmMapsConfig(enabled: false);

  factory FarmMapsConfig.fromBody(Object? body) {
    final data = body is Map && body['data'] is Map ? body['data'] as Map : const {};
    final token = '${data['public_token'] ?? ''}';
    final tiles = '${data['tile_url'] ?? ''}';
    final ok = data['enabled'] == true && token.startsWith('pk.') && tiles.startsWith('https://');
    if (!ok) return off;
    return FarmMapsConfig(
      enabled: true,
      publicToken: token,
      tileUrl: tiles,
      attribution: '${data['attribution'] ?? '© Mapbox © OpenStreetMap'}',
    );
  }
}

class FarmPlace {
  const FarmPlace({required this.address, required this.lat, required this.lng, this.name});
  final String address;
  final String? name;
  final double lat;
  final double lng;

  LatLng get point => LatLng(lat, lng);

  static FarmPlace? fromMap(Object? raw) {
    final p = pointFrom(raw);
    if (p == null || raw is! Map) return null;
    final address = '${raw['address'] ?? raw['name'] ?? ''}'.trim();
    return FarmPlace(
      address: address.isEmpty ? '${p.lat.toStringAsFixed(5)}, ${p.lng.toStringAsFixed(5)}' : address,
      name: raw['name'] == null ? null : '${raw['name']}',
      lat: p.lat,
      lng: p.lng,
    );
  }
}

class MapsApi {
  static FarmMapsConfig? _cached;
  static DateTime? _cachedAt;

  static Future<FarmMapsConfig> config({bool refresh = false}) async {
    final at = _cachedAt;
    if (!refresh && _cached != null && at != null && DateTime.now().difference(at).inMinutes < 10) {
      return _cached!;
    }
    try {
      final body = await ApiService.request(method: 'GET', path: '/maps/config');
      _cached = FarmMapsConfig.fromBody(body);
      _cachedAt = DateTime.now();
      return _cached!;
    } catch (_) {
      // Never cache a failure: a transient 401/network glitch must not lock
      // maps (and address tools) off for the next 10 minutes.
      return _cached ?? FarmMapsConfig.off;
    }
  }

  static Future<List<FarmPlace>> search(String query, {LatLng? near}) async {
    final q = Uri.encodeQueryComponent(query.trim());
    final nearPart = near == null ? '' : '&lat=${near.latitude}&lng=${near.longitude}';
    final body = await ApiService.request(method: 'GET', path: '/maps/geocode?q=$q$nearPart');
    return recordList(body).map(FarmPlace.fromMap).whereType<FarmPlace>().toList();
  }

  static Future<FarmPlace?> reverse(LatLng point) async {
    final body = await ApiService.request(
      method: 'GET',
      path: '/maps/reverse?lat=${point.latitude}&lng=${point.longitude}',
    );
    return FarmPlace.fromMap(body['data']);
  }

  /// GeoJSON [lng, lat] pairs from the server -> map points.
  static Future<({List<LatLng> line, num? km, num? minutes})> route(LatLng from, LatLng to) async {
    final body = await ApiService.request(method: 'POST', path: '/maps/route', body: {
      'from': {'lat': from.latitude, 'lng': from.longitude},
      'to': {'lat': to.latitude, 'lng': to.longitude},
    });
    final data = body['data'] is Map ? body['data'] as Map : const {};
    return (
      line: routeLine(data['geometry']),
      km: data['distance_km'] is num ? data['distance_km'] as num : null,
      minutes: data['duration_minutes'] is num ? data['duration_minutes'] as num : null,
    );
  }
}

List<LatLng> routeLine(Object? geometry) {
  if (geometry is! List) return const [];
  final out = <LatLng>[];
  for (final pair in geometry) {
    if (pair is List && pair.length >= 2 && pair[0] is num && pair[1] is num) {
      final lng = (pair[0] as num).toDouble();
      final lat = (pair[1] as num).toDouble();
      if (lat.abs() <= 90 && lng.abs() <= 180) out.add(LatLng(lat, lng));
    }
  }
  return out;
}

/// Nairobi CBD. Used only as the first view before any point is known.
const defaultMapCenter = LatLng(-1.286389, 36.817223);

class FarmMarker {
  const FarmMarker(this.point, this.icon, this.label);
  final LatLng point;
  final IconData icon;
  final String label;
}

/// Mapbox raster tiles through flutter_map, so the same widget works on the
/// web build and on Android without native SDK setup.
class FarmMapView extends StatelessWidget {
  const FarmMapView({
    super.key,
    required this.config,
    this.markers = const [],
    this.line = const [],
    this.center,
    this.zoom = 13,
    this.height = 240,
    this.onTap,
    this.controller,
  });

  final FarmMapsConfig config;
  final List<FarmMarker> markers;
  final List<LatLng> line;
  final LatLng? center;
  final double zoom;
  final double height;
  final void Function(LatLng point)? onTap;
  final MapController? controller;

  @override
  Widget build(BuildContext context) {
    if (!config.enabled) return const SizedBox.shrink();
    final points = [...markers.map((m) => m.point), ...line];
    final fit = points.length >= 2 && center == null
        ? CameraFit.coordinates(coordinates: points, padding: const EdgeInsets.all(36), maxZoom: 16)
        : null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: height,
        child: FlutterMap(
          mapController: controller,
          options: MapOptions(
            initialCenter: center ?? (points.isNotEmpty ? points.first : defaultMapCenter),
            initialZoom: zoom,
            initialCameraFit: fit,
            onTap: onTap == null ? null : (_, point) => onTap!(point),
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: config.tileUrl,
              additionalOptions: {'accessToken': config.publicToken ?? ''},
              userAgentPackageName: 'app.farm.mobile',
              tileDimension: 256,
              maxNativeZoom: 20,
            ),
            if (line.length >= 2)
              PolylineLayer(polylines: [
                Polyline(points: line, strokeWidth: 4, color: fgColor(context)),
              ]),
            MarkerLayer(markers: [
              for (final m in markers)
                Marker(
                  point: m.point,
                  width: 44,
                  height: 44,
                  child: Semantics(
                    label: m.label,
                    child: Icon(m.icon, size: 36, color: fgColor(context)),
                  ),
                ),
            ]),
            RichAttributionWidget(
              showFlutterMapAttribution: false,
              attributions: [TextSourceAttribution(config.attribution)],
            ),
          ],
        ),
      ),
    );
  }
}

/// Search an address or tap the map. Pops with the chosen [FarmPlace].
class AddressPickerPage extends StatefulWidget {
  const AddressPickerPage({super.key, required this.title, this.initial, this.previewConfig});
  final String title;
  final FarmPlace? initial;
  final FarmMapsConfig? previewConfig;

  @override
  State<AddressPickerPage> createState() => _AddressPickerPageState();
}

class _AddressPickerPageState extends State<AddressPickerPage> {
  final _query = TextEditingController();
  final _map = MapController();
  FarmMapsConfig _config = FarmMapsConfig.off;
  bool _loaded = false;
  List<FarmPlace> _results = const [];
  FarmPlace? _picked;
  Timer? _debounce;
  bool _searching = false;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _picked = widget.initial;
    if (widget.previewConfig != null) {
      _config = widget.previewConfig!;
      _loaded = true;
      return;
    }
    MapsApi.config().then((c) {
      if (mounted) setState(() {
        _config = c;
        _loaded = true;
      });
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onQuery(String value) {
    _debounce?.cancel();
    if (value.trim().length < 3) {
      setState(() => _results = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      setState(() => _searching = true);
      try {
        final found = await MapsApi.search(value, near: _picked?.point);
        if (mounted) setState(() => _results = found);
      } catch (_) {
        if (mounted) bizSnack(context, 'Search is unavailable right now');
      } finally {
        if (mounted) setState(() => _searching = false);
      }
    });
  }

  void _choose(FarmPlace place) {
    setState(() {
      _picked = place;
      _results = const [];
    });
    try {
      _map.move(place.point, 16);
    } catch (_) {}
  }

  Future<void> _tap(LatLng point) async {
    setState(() => _picked = FarmPlace(
          address: '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
          lat: point.latitude,
          lng: point.longitude,
        ));
    try {
      final place = await MapsApi.reverse(point);
      if (place != null && mounted) {
        setState(() => _picked = FarmPlace(address: place.address, name: place.name, lat: point.latitude, lng: point.longitude));
      }
    } catch (_) {}
  }

  Future<void> _useMyLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final here = await readPartnerPosition();
      if (here == null) {
        if (mounted) bizSnack(context, 'Location is off or not allowed');
        return;
      }
      final point = LatLng(here.lat, here.lng);
      // Device GPS works without map tiles; only move the map when it is drawn.
      if (_config.enabled) {
        try {
          _map.move(point, 16);
        } catch (_) {}
      }
      await _tap(point);
    } catch (_) {
      if (mounted) bizSnack(context, 'Could not read your location');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final picked = _picked;
    return BizScaffold(
      title: widget.title,
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(
          controller: _query,
          onChanged: _onQuery,
          textInputAction: TextInputAction.search,
          decoration: bizInput(context, 'Search an address or place'),
        ),
        if (_searching) const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator()),
        for (final place in _results)
          BizTile(
            title: place.name ?? place.address,
            subtitle: place.address,
            leading: Icons.place_outlined,
            onTap: () => _choose(place),
          ),
        const SizedBox(height: 12),
        if (!_loaded)
          const Center(child: CircularProgressIndicator())
        else if (_config.enabled) ...[
          FarmMapView(
            config: _config,
            controller: _map,
            height: 320,
            center: picked?.point ?? defaultMapCenter,
            zoom: picked == null ? 12 : 16,
            markers: [if (picked != null) FarmMarker(picked.point, Icons.location_on, 'Chosen point')],
            onTap: _tap,
          ),
          const SizedBox(height: 6),
          Text('Tap the map to drop the pin exactly.', style: TextStyle(color: mutedColor(context), fontSize: 12)),
        ] else
          Text('Map preview is unavailable right now. You can still tap Use my location or type your address on the previous screen.',
              style: TextStyle(color: mutedColor(context))),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          style: secondaryButtonStyle(context),
          onPressed: _locating ? null : _useMyLocation,
          icon: _locating
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.my_location),
          label: Text(_locating ? 'Locating...' : 'Use my location'),
        ),
        if (picked != null) ...[
          const SizedBox(height: 12),
          BizCard(
            padding: const EdgeInsets.all(14),
            child: Text(picked.address, style: TextStyle(color: fgColor(context), fontWeight: FontWeight.w600)),
          ),
        ],
        const SizedBox(height: 12),
        ElevatedButton(
          style: primaryButtonStyle(context),
          onPressed: picked == null ? null : () => Navigator.of(context).pop(picked),
          child: const Text('Use this address'),
        ),
      ]),
    );
  }
}

/// Pickup, delivery and the latest courier position for one shipment.
/// Refreshes every 20 seconds while the screen is open.
class ShipmentMapCard extends StatefulWidget {
  const ShipmentMapCard({super.key, required this.shipmentId, this.previewConfig, this.previewTracking});
  final String shipmentId;
  final FarmMapsConfig? previewConfig;
  final Map<String, dynamic>? previewTracking;

  @override
  State<ShipmentMapCard> createState() => _ShipmentMapCardState();
}

class _ShipmentMapCardState extends State<ShipmentMapCard> {
  FarmMapsConfig _config = FarmMapsConfig.off;
  Map<String, dynamic>? _tracking;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.previewConfig != null) {
      _config = widget.previewConfig!;
      _tracking = widget.previewTracking;
      return;
    }
    MapsApi.config().then((c) {
      if (!mounted) return;
      setState(() => _config = c);
      if (c.enabled && widget.shipmentId.isNotEmpty) {
        _load();
        _timer = Timer.periodic(const Duration(seconds: 20), (_) => _load());
      }
    });
  }

  Future<void> _load() async {
    try {
      final body = await ApiService.request(method: 'GET', path: '/cargo/shipments/${widget.shipmentId}/tracking');
      if (mounted) setState(() => _tracking = body['data'] is Map ? Map<String, dynamic>.from(body['data'] as Map) : null);
    } catch (_) {}
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = _tracking;
    if (!_config.enabled || t == null) return const SizedBox.shrink();
    final pickup = pointFrom(t['pickup']);
    final drop = pointFrom(t['delivery']);
    final courier = pointFrom(t['courier']);
    final markers = <FarmMarker>[
      if (pickup != null) FarmMarker(LatLng(pickup.lat, pickup.lng), Icons.trip_origin, 'Pickup'),
      if (drop != null) FarmMarker(LatLng(drop.lat, drop.lng), Icons.flag, 'Delivery'),
      if (courier != null) FarmMarker(LatLng(courier.lat, courier.lng), Icons.local_shipping, 'Courier'),
    ];
    if (markers.isEmpty) return const SizedBox.shrink();
    final eta = t['eta_minutes'];
    final km = t['distance_km'];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FarmMapView(config: _config, markers: markers, height: 260),
      const SizedBox(height: 6),
      Text(
        [
          if (km != null) '$km km by road',
          if (eta != null) 'about $eta min',
          courier == null ? 'Courier position appears once they share it' : 'Courier position updates every 20 s',
        ].join(' · '),
        style: TextStyle(color: mutedColor(context), fontSize: 12),
      ),
      const SizedBox(height: 12),
    ]);
  }
}
