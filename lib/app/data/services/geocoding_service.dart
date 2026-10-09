import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:go/app/data/models/address_search_result.dart';
import 'package:go/app/data/providers/database_provider.dart';

class GeocodingService {
  static const String _nominatimUrl = 'https://nominatim.openstreetmap.org/search';

  /// Busca endereços de forma híbrida:
  /// 1. Pesquisa no banco local offline (tbl_lugares).
  /// 2. Se houver conexão com internet, busca na API OpenStreetMap Nominatim.
  /// 3. Mescla os resultados priorizando locais próximos/offline e complementando com dados online.
  Future<List<AddressSearchResult>> search(String query) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return [];

    final results = <AddressSearchResult>[];

    // 1. Sempre tenta buscar primeiro na base local offline (rápido e garantido)
    try {
      final offlineResults = await DatabaseProvider.searchPlaces(cleanQuery);
      results.addAll(offlineResults);
    } catch (_) {
      // Ignora erro local caso ocorra
    }

    // 2. Tenta complementar com busca online no OpenStreetMap Nominatim
    try {
      final uri = Uri.parse(
        '$_nominatimUrl?q=${Uri.encodeComponent(cleanQuery)}&format=json&addressdetails=1&countrycodes=br&limit=6',
      );

      final response = await http
          .get(
            uri,
            headers: {
              'User-Agent': 'GoOfflineNavigationApp/1.0 (offline.navigation.brazil@example.com)',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        for (var item in data) {
          if (item is Map<String, dynamic>) {
            final onlineResult = AddressSearchResult.fromNominatim(item);
            // Evita duplicatas aproximadas
            final alreadyPresent = results.any(
              (r) =>
                  (r.latitude - onlineResult.latitude).abs() < 0.001 &&
                  (r.longitude - onlineResult.longitude).abs() < 0.001,
            );
            if (!alreadyPresent) {
              results.add(onlineResult);
            }
          }
        }
      }
    } catch (_) {
      // Falha de rede ou timeout: o app continua normalmente com os resultados locais offline
    }

    return results;
  }
}
