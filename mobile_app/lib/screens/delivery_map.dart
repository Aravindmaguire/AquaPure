import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/delivery_pin.dart';

class DeliveryMap extends StatefulWidget {
  const DeliveryMap({super.key, this.initial, this.baseLayer});
  final DeliveryPin? initial;
  final Widget? baseLayer;
  @override
  State<DeliveryMap> createState() => _DeliveryMapState();
}

class _DeliveryMapState extends State<DeliveryMap> {
  final controller = MapController();
  late bool selected = widget.initial != null;
  bool locating = false, offline = false;
  int attempt = 0;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void choose(LatLng point, double zoom) {
    controller.move(point, zoom);
    setState(() => selected = true);
  }

  Future<void> locate() async {
    setState(() => locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        message('Location is off. Turn it on or tap the map.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && mounted) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        message('Tap the map or allow location in Android app settings.');
        return;
      }
      if (!mounted) return;
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (mounted && locating) {
        choose(LatLng(position.latitude, position.longitude), 16);
      }
    } catch (_) {
      message('Location unavailable. Tap the map or enter your address.');
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  Future<void> attribution() async {
    try {
      if (await launchUrl(
        Uri.parse('https://www.openstreetmap.org/copyright'),
      )) {
        return;
      }
    } catch (_) {}
    message('Visit openstreetmap.org/copyright for licence details.');
  }

  Widget tiles(int generation) => TileLayer(
    key: ValueKey(generation),
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    userAgentPackageName: 'com.example.water_purifier_app',
    tileProvider: NetworkTileProvider(
      headers: {'User-Agent': 'AquaPure/1.0 (com.example.water_purifier_app)'},
    ),
    maxNativeZoom: 19,
    panBuffer: 0,
    errorTileCallback: (_, _, _) {
      if (!mounted || offline || attempt != generation) return;
      WidgetsBinding.instance.ensureVisualUpdate();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !offline && generation == attempt) {
          setState(() => offline = true);
        }
      });
    },
  );

  late Widget layer = tiles(attempt);

  @override
  Widget build(BuildContext context) {
    final initial = widget.initial;
    return Scaffold(
      appBar: AppBar(title: const Text('Delivery location')),
      body: SafeArea(
        child: Column(
          children: [
            if (offline)
              ListTile(
                title: const Text(
                  'Map unavailable. Go back to type an address.',
                ),
                trailing: TextButton(
                  onPressed: () => setState(() {
                    offline = false;
                    layer = tiles(++attempt);
                  }),
                  child: const Text('Retry'),
                ),
              ),
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  FlutterMap(
                    mapController: controller,
                    options: MapOptions(
                      initialCenter: initial == null
                          ? const LatLng(20.59, 78.96)
                          : LatLng(initial.latitude, initial.longitude),
                      initialZoom: initial == null ? 4.5 : 16,
                      minZoom: 2,
                      maxZoom: 19,
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                      ),
                      onTap: (_, point) {
                        if (!locating) choose(point, controller.camera.zoom);
                      },
                      onPositionChanged: (_, gesture) {
                        if (gesture && !selected && !locating) {
                          setState(() => selected = true);
                        }
                      },
                    ),
                    children: [widget.baseLayer ?? layer],
                  ),
                  IgnorePointer(
                    child: Transform.translate(
                      offset: const Offset(0, -21),
                      child: const Icon(
                        Icons.location_pin,
                        size: 42,
                        color: Colors.red,
                        shadows: [Shadow(color: Colors.white, blurRadius: 5)],
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Material(
                      color: Colors.white,
                      child: InkWell(
                        onTap: attribution,
                        child: const Padding(
                          padding: EdgeInsets.all(6),
                          child: Text(
                            '© OpenStreetMap contributors',
                            style: TextStyle(
                              color: Colors.blueGrey,
                              fontSize: 13,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Tap or move the map to place the pin at your entrance.',
                    textAlign: TextAlign.center,
                  ),
                  TextButton.icon(
                    onPressed: locating ? null : locate,
                    icon: const Icon(Icons.my_location),
                    label: Text(
                      locating ? 'Finding location…' : 'Use current location',
                    ),
                  ),
                  FilledButton(
                    onPressed: !selected || locating
                        ? null
                        : () {
                            final center = controller.camera.center;
                            Navigator.pop(
                              context,
                              DeliveryPin(
                                center.latitude.clamp(-90, 90).toDouble(),
                                (center.longitude + 180) % 360 - 180,
                              ),
                            );
                          },
                    child: const Text('Use this pin'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
