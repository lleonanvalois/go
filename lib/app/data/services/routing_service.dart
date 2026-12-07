import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:go/app/data/providers/database_provider.dart';
import 'package:go/app/data/services/offline_routing_service.dart';

class RouteResult {
  final List<LatLng> points;
  final double distanceMeters;
  final int durationSeconds;
  final String summary;
  final bool isOnline;

  const RouteResult({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.summary,
    required this.isOnline,
  });
}

class RoutingService {
  static const String _osrmBaseUrl = 'https://router.project-osrm.org/route/v1/driving';
  final OfflineRoutingService _offlineRoutingService = OfflineRoutingService();

  /// Calcula a rota com máxima fidelidade viária (seguindo ruas reais, curvas e avenidas).
  /// 1. Tenta primeiro via OSRM (OpenStreetMap Engine online), obtendo centenas de pontos de geometria viária precisa.
  /// 2. Se falhar ou estiver sem internet, aciona o fallback offline com SQLite + A*.
  Future<RouteResult> calculateRoute(LatLng origin, LatLng destination) async {
    // 1. Tenta rota online de alta precisão via OSRM
    try {
      final onlineRoute = await _fetchOsrmRoute(origin, destination);
      if (onlineRoute != null && onlineRoute.points.isNotEmpty) {
        return onlineRoute;
      }
    } catch (_) {
      // Falha online: segue para fallback offline
    }

    // 2. Fallback offline
    return await _calculateOfflineRoute(origin, destination);
  }

  Future<RouteResult?> _fetchOsrmRoute(LatLng origin, LatLng destination) async {
    final coords = '${origin.longitude},${origin.latitude};${destination.longitude},${destination.latitude}';
    final uri = Uri.parse('$_osrmBaseUrl/$coords?overview=full&geometries=geojson&steps=true');

    final response = await http
        .get(
          uri,
          headers: {
            'User-Agent': 'GoOfflineNavigationApp/1.0 (offline.navigation.brazil@example.com)',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 6));

    if (response.statusCode != 200) return null;

    final data = jsonDecode(response.body);
    if (data['code'] != 'Ok' || (data['routes'] as List).isEmpty) return null;

    final route = data['routes'][0];
    final geometry = route['geometry'];
    final rawCoords = geometry['coordinates'] as List;

    final points = <LatLng>[];
    for (var c in rawCoords) {
      if (c is List && c.length >= 2) {
        final lon = (c[0] as num).toDouble();
        final lat = (c[1] as num).toDouble();
        points.add(LatLng(lat, lon));
      }
    }

    final distance = (route['distance'] as num).toDouble();
    final duration = (route['duration'] as num).round();
    final summary = (route['summary'] as String? ?? 'Rota viária precisa');

    return RouteResult(
      points: points,
      distanceMeters: distance,
      durationSeconds: duration,
      summary: summary,
      isOnline: true,
    );
  }

  Future<RouteResult> _calculateOfflineRoute(LatLng origin, LatLng destination) async {
    final nodesData = await DatabaseProvider.getNodes();
    final edgesData = await DatabaseProvider.getEdges();

    final nodes = nodesData
        .map(
          (n) => Node(
            (n['co_no'] ?? n['id']) as int,
            ((n['nu_latitude'] ?? n['lat']) as num).toDouble(),
            ((n['nu_longitude'] ?? n['lon']) as num).toDouble(),
          ),
        )
        .toList();

    final edges = edgesData
        .map(
          (e) => Edge(
            (e['co_no_origem'] ?? e['source']) as int,
            (e['co_no_destino'] ?? e['target']) as int,
            ((e['nu_distancia'] ?? e['distance']) as num).toDouble(),
          ),
        )
        .toList();

    const distanceCalc = Distance();

    if (nodes.isEmpty) {
      final directDist = distanceCalc.as(LengthUnit.Meter, origin, destination);
      return RouteResult(
        points: [origin, destination],
        distanceMeters: directDist,
        durationSeconds: (directDist / (40000 / 3600)).round(),
        summary: 'Rota direta',
        isOnline: false,
      );
    }

    // Busca nós mais próximos
    Node? startNode;
    Node? endNode;
    double minStart = double.infinity;
    double minEnd = double.infinity;

    for (var n in nodes) {
      final dStart = distanceCalc.as(LengthUnit.Meter, origin, LatLng(n.lat, n.lon));
      if (dStart < minStart) {
        minStart = dStart;
        startNode = n;
      }

      final dEnd = distanceCalc.as(LengthUnit.Meter, destination, LatLng(n.lat, n.lon));
      if (dEnd < minEnd) {
        minEnd = dEnd;
        endNode = n;
      }
    }

    final startId = startNode?.id ?? nodes.first.id;
    final endId = endNode?.id ?? nodes.last.id;

    final pathIds = await _offlineRoutingService.calculateRoute(
      RoutingParams(startId, endId, nodes, edges),
    );

    final points = <LatLng>[origin];
    for (var id in pathIds) {
      final match = nodes.where((n) => n.id == id);
      if (match.isNotEmpty) {
        points.add(LatLng(match.first.lat, match.first.lon));
      }
    }
    points.add(destination);

    double totalDist = 0.0;
    for (int i = 0; i < points.length - 1; i++) {
      totalDist += distanceCalc.as(LengthUnit.Meter, points[i], points[i + 1]);
    }

    return RouteResult(
      points: points,
      distanceMeters: totalDist,
      durationSeconds: (totalDist / (40000 / 3600)).round(),
      summary: 'Malha offline',
      isOnline: false,
    );
  }
}
