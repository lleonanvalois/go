import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:get/get.dart' hide Node;
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_map_mbtiles/flutter_map_mbtiles.dart';
import 'package:go/app/data/models/address_search_result.dart';
import 'package:go/app/data/providers/database_provider.dart';
import 'package:go/app/data/services/offline_routing_service.dart';
import 'package:go/app/data/services/offline_map_service.dart';
import 'package:go/app/data/services/geocoding_service.dart';

class MapController extends GetxController {
  final double initialLat = -15.793889;
  final double initialLon = -47.882778;

  final fm.MapController flutterMapController = fm.MapController();
  final TextEditingController searchInputController = TextEditingController();

  // Estados de busca e geocodificação
  final GeocodingService _geocodingService = GeocodingService();
  final searchQuery = ''.obs;
  final searchResults = <AddressSearchResult>[].obs;
  final isSearching = false.obs;
  Timer? _debounceTimer;

  // Estados de rota e destino
  final isRouteCalculated = false.obs;
  final isCalculatingRoute = false.obs;
  final isOfflineMapActive = false.obs;
  final routePoints = <LatLng>[].obs;

  final selectedDestination = Rxn<AddressSearchResult>();
  final destinationPoint = Rxn<LatLng>();
  final userCurrentLocation = Rxn<LatLng>();

  final estimatedDistance = ''.obs;
  final estimatedDuration = ''.obs;

  final OfflineMapService offlineMapService = OfflineMapService();
  MbTilesTileProvider? get offlineTileProvider => offlineMapService.tileProvider;

  @override
  void onInit() {
    super.onInit();
    userCurrentLocation.value = LatLng(initialLat, initialLon);
    _checkOfflineMap();
    _fetchCurrentLocation();
  }

  Future<void> _checkOfflineMap() async {
    final available = await offlineMapService.initOfflineMap();
    isOfflineMapActive.value = available;
  }

  Future<void> _fetchCurrentLocation() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(timeLimit: Duration(seconds: 4)),
      );
      userCurrentLocation.value = LatLng(pos.latitude, pos.longitude);
    } catch (_) {
      // Mantém localização padrão de Brasília se GPS não estiver pronto
    }
  }

  void onSearchChanged(String query) {
    searchQuery.value = query;
    _debounceTimer?.cancel();

    if (query.trim().length < 2) {
      searchResults.clear();
      isSearching.value = false;
      return;
    }

    isSearching.value = true;
    _debounceTimer = Timer(const Duration(milliseconds: 350), () async {
      try {
        final results = await _geocodingService.search(query);
        searchResults.assignAll(results);
      } catch (_) {
        searchResults.clear();
      } finally {
        isSearching.value = false;
      }
    });
  }

  void clearSearch() {
    searchInputController.clear();
    searchQuery.value = '';
    searchResults.clear();
    isSearching.value = false;
  }

  void clearDestination() {
    selectedDestination.value = null;
    destinationPoint.value = null;
    routePoints.clear();
    isRouteCalculated.value = false;
    clearSearch();
  }

  Future<void> selectDestination(AddressSearchResult destination) async {
    selectedDestination.value = destination;
    final dest = LatLng(destination.latitude, destination.longitude);
    destinationPoint.value = dest;
    searchInputController.text = destination.name;
    searchQuery.value = destination.name;
    searchResults.clear();

    // Move a câmera para o destino selecionado inicialmente
    flutterMapController.move(dest, 16.0);

    // Calcula a rota automaticamente
    await calculateRouteToDestination(dest);
  }

  Future<void> calculateRouteToDestination(LatLng target) async {
    isCalculatingRoute.value = true;
    try {
      // 1. Obtém posição atual do usuário (ou usa a padrão)
      LatLng origin = userCurrentLocation.value ?? LatLng(initialLat, initialLon);
      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(timeLimit: Duration(seconds: 3)),
        );
        origin = LatLng(pos.latitude, pos.longitude);
        userCurrentLocation.value = origin;
      } catch (_) {
        // Fallback para localização já conhecida
      }

      // 2. Busca nós e arestas no SQLite (nomenclatura tbl_*)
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

      if (nodes.isEmpty) return;

      // 3. Encontra os nós mais próximos da origem e do destino
      final distanceCalc = const Distance();
      Node? startNode;
      Node? endNode;
      double minStartDist = double.infinity;
      double minEndDist = double.infinity;

      for (var node in nodes) {
        final dStart = distanceCalc.as(
          LengthUnit.Meter,
          origin,
          LatLng(node.lat, node.lon),
        );
        if (dStart < minStartDist) {
          minStartDist = dStart;
          startNode = node;
        }

        final dEnd = distanceCalc.as(
          LengthUnit.Meter,
          target,
          LatLng(node.lat, node.lon),
        );
        if (dEnd < minEndDist) {
          minEndDist = dEnd;
          endNode = node;
        }
      }

      final startId = startNode?.id ?? nodes.first.id;
      final endId = endNode?.id ?? nodes.last.id;

      // 4. Executa o algoritmo A* no Isolate
      final routingService = OfflineRoutingService();
      final pathNodeIds = await routingService.calculateRoute(
        RoutingParams(startId, endId, nodes, edges),
      );

      final newRoute = <LatLng>[];
      newRoute.add(origin);

      for (var id in pathNodeIds) {
        final node = nodes.firstWhereOrNull((n) => n.id == id);
        if (node != null) {
          newRoute.add(LatLng(node.lat, node.lon));
        }
      }

      newRoute.add(target);
      routePoints.assignAll(newRoute);
      isRouteCalculated.value = true;

      // 5. Calcula distância total e tempo estimado
      double totalDistMeters = 0.0;
      for (int i = 0; i < newRoute.length - 1; i++) {
        totalDistMeters += distanceCalc.as(
          LengthUnit.Meter,
          newRoute[i],
          newRoute[i + 1],
        );
      }

      if (totalDistMeters >= 1000) {
        estimatedDistance.value = '${(totalDistMeters / 1000).toStringAsFixed(1)} km';
      } else {
        estimatedDistance.value = '${totalDistMeters.toInt()} m';
      }

      // Estimativa com base em velocidade urbana média de 40 km/h
      final minutes = mathMax(1, (totalDistMeters / (40000 / 60)).round());
      estimatedDuration.value = '$minutes min';

      // Enquadra a visão para que o motorista veja a rota
      final centerLat = (origin.latitude + target.latitude) / 2;
      final centerLon = (origin.longitude + target.longitude) / 2;
      flutterMapController.move(LatLng(centerLat, centerLon), 15.0);
    } finally {
      isCalculatingRoute.value = false;
    }
  }

  int mathMax(int a, int b) => a > b ? a : b;

  @override
  void onClose() {
    _debounceTimer?.cancel();
    searchInputController.dispose();
    offlineMapService.dispose();
    super.onClose();
  }
}
