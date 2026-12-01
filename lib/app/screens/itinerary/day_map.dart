import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../models/itinerary.dart';
import '../../../services/maps/maps_loader.dart';

/// 그날 일정의 장소를 방문 순서대로 핀과 선으로 보여준다 (활동지 #9).
/// 지도 키가 없거나 지원하지 않는 기기에서는 아무것도 그리지 않는다.
class DayMap extends StatefulWidget {
  const DayMap({super.key, required this.stops});

  final List<RouteStop> stops;

  @override
  State<DayMap> createState() => _DayMapState();
}

class _DayMapState extends State<DayMap> {
  static final _ready = ensureMapsReady();
  GoogleMapController? _controller;

  @override
  void didUpdateWidget(DayMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_samePlaces(oldWidget.stops, widget.stops)) _fit();
  }

  bool _samePlaces(List<RouteStop> a, List<RouteStop> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].place.id != b[i].place.id) return false;
    }
    return true;
  }

  LatLng _point(Place place) => LatLng(place.lat!, place.lng!);

  void _fit() {
    final controller = _controller;
    if (controller == null || widget.stops.isEmpty) return;
    if (widget.stops.length == 1) {
      controller.animateCamera(
        CameraUpdate.newLatLngZoom(_point(widget.stops.first.place), 14),
      );
      return;
    }
    final points = widget.stops.map((s) => _point(s.place));
    final bounds = LatLngBounds(
      southwest: LatLng(
        points.map((p) => p.latitude).reduce(math.min),
        points.map((p) => p.longitude).reduce(math.min),
      ),
      northeast: LatLng(
        points.map((p) => p.latitude).reduce(math.max),
        points.map((p) => p.longitude).reduce(math.max),
      ),
    );
    controller.animateCamera(CameraUpdate.newLatLngBounds(bounds, 48));
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return FutureBuilder<bool>(
      future: _ready,
      builder: (context, snapshot) {
        if (snapshot.data != true || widget.stops.isEmpty) {
          return const SizedBox.shrink();
        }
        final stops = widget.stops;
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 220,
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: _point(stops.first.place),
                zoom: 12,
              ),
              onMapCreated: (controller) {
                _controller = controller;
                // 지도가 자리를 잡은 뒤에 모든 핀이 보이게 맞춘다.
                Future.delayed(const Duration(milliseconds: 300), _fit);
              },
              markers: {
                for (final stop in stops)
                  Marker(
                    markerId: MarkerId(stop.place.id),
                    position: _point(stop.place),
                    infoWindow: InfoWindow(
                      title: '${stop.order}. ${stop.place.name}',
                      snippet: stop.place.address,
                    ),
                  ),
              },
              polylines: {
                if (stops.length > 1)
                  Polyline(
                    polylineId: const PolylineId('route'),
                    points: [for (final stop in stops) _point(stop.place)],
                    color: color,
                    width: 3,
                  ),
              },
              myLocationButtonEnabled: false,
              mapToolbarEnabled: false,
              zoomControlsEnabled: false,
            ),
          ),
        );
      },
    );
  }
}
