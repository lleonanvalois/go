import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:go/app/data/models/address_search_result.dart';
import 'package:go/app/data/providers/database_provider.dart';

class GeocodingService {
  static const String _photonUrl = 'https://photon.komoot.io/api';
  static const String _nominatimUrl = 'https://nominatim.openstreetmap.org/search';

  /// Busca híbrida e resiliente de endereços em 3 camadas:
  /// 1. Banco local offline SQLite (tbl_lugares) - instantâneo e 100% garantido.
  /// 2. Photon API (OpenStreetMap Engine ultrarrápido em ~200ms com priorização geográfica por lat/lon).
  /// 3. Nominatim API como fallback complementar.
  Future<List<AddressSearchResult>> search(
    String query, {
    LatLng? userLocation,
  }) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return [];

    final results = <AddressSearchResult>[];

    // 1. Pesquisa prioritária na base local SQLite (0ms, 100% offline)
    try {
      final offlineResults = await DatabaseProvider.searchPlaces(cleanQuery);
      results.addAll(offlineResults);
    } catch (_) {}

    // 2. Busca online ultrarrápida via Photon API (Komoot / OSM) com viés de localização
    try {
      var photonUriString = '$_photonUrl/?q=${Uri.encodeComponent(cleanQuery)}&limit=8';
      if (userLocation != null) {
        photonUriString += '&lat=${userLocation.latitude}&lon=${userLocation.longitude}';
      }

      final photonResponse = await http
          .get(
            Uri.parse(photonUriString),
            headers: {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 4));

      if (photonResponse.statusCode == 200) {
        final data = jsonDecode(photonResponse.body);
        final features = (data['features'] as List?) ?? [];

        for (var f in features) {
          if (f is Map<String, dynamic>) {
            final item = AddressSearchResult.fromPhoton(f);
            _addIfNotPresent(results, item);
          }
        }
      }

      // Se nenhum resultado online foi retornado e a busca continha termos como 'residencial', 'condominio', etc.
      // Tenta buscar sem o prefixo genérico para encontrar o bairro/conjunto no mapa
      if (results.isEmpty) {
        final stripped = cleanQuery
            .replaceAll(
              RegExp(
                r'(residencial|condomínio|condominio|cond\.|edifício|edificio|ed\.|conjunto)',
                caseSensitive: false,
              ),
              '',
            )
            .trim();

        if (stripped.isNotEmpty && stripped.length >= 3) {
          var retryUri = '$_photonUrl/?q=${Uri.encodeComponent(stripped)}&limit=6';
          if (userLocation != null) {
            retryUri += '&lat=${userLocation.latitude}&lon=${userLocation.longitude}';
          }
          final retryRes = await http
              .get(Uri.parse(retryUri), headers: {'Accept': 'application/json'})
              .timeout(const Duration(seconds: 4));

          if (retryRes.statusCode == 200) {
            final data = jsonDecode(retryRes.body);
            final features = (data['features'] as List?) ?? [];
            for (var f in features) {
              if (f is Map<String, dynamic>) {
                final item = AddressSearchResult.fromPhoton(f);
                _addIfNotPresent(results, item);
              }
            }
          }
        }
      }
    } catch (_) {
      // Falha do Photon segue para Nominatim
    }

    // 3. Fallback complementar via Nominatim (se ainda tiver poucos resultados)
    if (results.length < 3) {
      try {
        final nomUri = Uri.parse(
          '$_nominatimUrl?q=${Uri.encodeComponent(cleanQuery)}&format=json&addressdetails=1&countrycodes=br&limit=5',
        );

        final response = await http
            .get(
              nomUri,
              headers: {
                'User-Agent': 'GoOfflineNavigationApp/1.0 (offline.navigation.brazil@example.com)',
                'Accept': 'application/json',
              },
            )
            .timeout(const Duration(seconds: 5));

        if (response.statusCode == 200) {
          final List<dynamic> data = jsonDecode(response.body);
          for (var item in data) {
            if (item is Map<String, dynamic>) {
              final onlineResult = AddressSearchResult.fromNominatim(item);
              _addIfNotPresent(results, onlineResult);
            }
          }
        }
      } catch (_) {}
    }

    return results;
  }

  void _addIfNotPresent(List<AddressSearchResult> list, AddressSearchResult candidate) {
    final alreadyPresent = list.any(
      (r) =>
          (r.latitude - candidate.latitude).abs() < 0.0008 &&
          (r.longitude - candidate.longitude).abs() < 0.0008,
    );
    if (!alreadyPresent && candidate.latitude != 0.0 && candidate.longitude != 0.0) {
      list.add(candidate);
    }
  }
}
