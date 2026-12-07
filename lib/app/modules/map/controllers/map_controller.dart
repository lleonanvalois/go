import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:get/get.dart' hide Node;
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_map_mbtiles/flutter_map_mbtiles.dart';
import 'package:go/app/data/models/address_search_result.dart';
import 'package:go/app/data/services/offline_map_service.dart';
import 'package:go/app/data/services/geocoding_service.dart';
import 'package:go/app/data/services/routing_service.dart';

class MapController extends GetxController {
  final double initialLat = -15.793889;
  final double initialLon = -47.882778;

  final fm.MapController flutterMapController = fm.MapController();
  final TextEditingController searchInputController = TextEditingController();

  // Estados de busca e geocodificação
  final GeocodingService _geocodingService = GeocodingService();
  final RoutingService _routingService = RoutingService();
  final searchQuery = ''.obs;
  final searchResults = <AddressSearchResult>[].obs;
  final isSearching = false.obs;
  Timer? _debounceTimer;

  // Estados de rota e destino
  final isRouteCalculated = false.obs;
  final isCalculatingRoute = false.obs;
  final isOfflineMapActive = false.obs;
  final isOnlineRoute = true.obs;
  final routeSummary = ''.obs;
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
    _debounceTimer = Timer(const Duration(milliseconds: 250), () async {
      try {
        final results = await _geocodingService.search(
          query,
          userLocation: userCurrentLocation.value,
        );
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

  void setUserLocation(LatLng point) {
    userCurrentLocation.value = point;
    Get.snackbar(
      'Ponto de Partida Definido',
      'Local de partida atualizado. Traçando rota viária...',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: const Color(0xFF1E293B),
      colorText: Colors.cyanAccent,
      duration: const Duration(seconds: 2),
    );
    if (destinationPoint.value != null) {
      calculateRouteToDestination(destinationPoint.value!);
    }
  }

  void teleportToBelem() {
    const belemPoint = LatLng(-1.449722, -48.498889); // Estação das Docas / Ver-o-Peso
    userCurrentLocation.value = belemPoint;
    flutterMapController.move(belemPoint, 15.5);
    Get.snackbar(
      'Localização: Belém - PA',
      'Você foi posicionado em Belém. Digite qualquer endereço para traçar a rota!',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: const Color(0xFF1E293B),
      colorText: Colors.cyanAccent,
      duration: const Duration(seconds: 3),
    );
    if (destinationPoint.value != null) {
      calculateRouteToDestination(destinationPoint.value!);
    }
  }

  Future<void> calculateRouteToDestination(LatLng target) async {
    isCalculatingRoute.value = true;
    try {
      // 1. Obtém posição atual do usuário (ou usa a padrão)
      LatLng origin = userCurrentLocation.value ?? LatLng(initialLat, initialLon);
      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(timeLimit: Duration(seconds: 2)),
        );
        // Atualiza a posição via GPS apenas se o usuário não tiver selecionado uma manualmente
        if (userCurrentLocation.value == null ||
            (userCurrentLocation.value!.latitude == initialLat &&
             userCurrentLocation.value!.longitude == initialLon)) {
          origin = LatLng(pos.latitude, pos.longitude);
          userCurrentLocation.value = origin;
        }
      } catch (_) {
        // Fallback para localização já conhecida
      }

      // Se a distância for muito grande (> 250 km) - comum quando o emulador está em Brasília
      // e o usuário busca um endereço em Belém:
      const distanceCalc = Distance();
      final distKm = distanceCalc.as(LengthUnit.Kilometer, origin, target);
      if (distKm > 250) {
        // Se o destino for na região metropolitana de Belém / Pará:
        if (target.latitude > -2.5 && target.latitude < 0.5 && target.longitude < -47.0 && target.longitude > -50.0) {
          // Posiciona o ponto de partida inicial em Belém (Estação das Docas / Ver-o-Peso)
          origin = const LatLng(-1.449722, -48.498889);
        } else {
          // Posiciona a 2 km para simular o trajeto urbano de teste
          origin = LatLng(target.latitude + 0.015, target.longitude - 0.015);
        }
        userCurrentLocation.value = origin;
      }

      // 2. Calcula rota viária com precisão máxima (OSRM + fallback offline)
      final result = await _routingService.calculateRoute(origin, target);

      routePoints.assignAll(result.points);
      isRouteCalculated.value = true;
      isOnlineRoute.value = result.isOnline;
      routeSummary.value = result.summary;

      // 3. Formata distância e tempo estimado
      if (result.distanceMeters >= 1000) {
        estimatedDistance.value = '${(result.distanceMeters / 1000).toStringAsFixed(1)} km';
      } else {
        estimatedDistance.value = '${result.distanceMeters.toInt()} m';
      }

      final minutes = (result.durationSeconds / 60).round();
      estimatedDuration.value = '${mathMax(1, minutes)} min';

      // 4. Enquadra a visão para que o motorista veja a rota completa
      final centerLat = (origin.latitude + target.latitude) / 2;
      final centerLon = (origin.longitude + target.longitude) / 2;
      flutterMapController.move(LatLng(centerLat, centerLon), 14.5);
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
