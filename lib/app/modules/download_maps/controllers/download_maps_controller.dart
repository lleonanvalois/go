import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go/app/data/services/map_package_manager_service.dart';

class DownloadMapsController extends GetxController {
  final MapPackageManagerService packageService = MapPackageManagerService();
  
  // Status de cada região: baixada ou não
  final downloadedMap = <String, bool>{}.obs;
  // Progresso de download ativo por ID da região: 0.0 a 1.0
  final downloadProgress = <String, double>{}.obs;
  // Regiões que estão baixando no momento
  final downloadingMap = <String, bool>{}.obs;

  // Filtros e pesquisa
  final searchQuery = ''.obs;
  final selectedCategory = 'Todos'.obs;
  final TextEditingController searchController = TextEditingController();

  final List<String> categories = const [
    'Todos',
    'Baixados',
    'Norte',
    'Nordeste',
    'Centro-Oeste',
    'Sudeste',
    'Sul',
  ];

  List<MapRegion> get regions => MapPackageManagerService.availableRegions;

  List<MapRegion> get filteredRegions {
    final query = searchQuery.value.trim().toLowerCase();
    final category = selectedCategory.value;

    return regions.where((region) {
      if (category == 'Baixados') {
        final isDownloaded = downloadedMap[region.id] ?? false;
        if (!isDownloaded) return false;
      } else if (category != 'Todos') {
        if (region.macroRegion != category) return false;
      }

      if (query.isNotEmpty) {
        final matchesName = region.name.toLowerCase().contains(query);
        final matchesCode = region.stateCode.toLowerCase().contains(query);
        final matchesRegion = region.macroRegion.toLowerCase().contains(query);
        if (!matchesName && !matchesCode && !matchesRegion) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  int get downloadedCount =>
      regions.where((r) => downloadedMap[r.id] == true).length;

  double get totalDownloadedMb => regions
      .where((r) => downloadedMap[r.id] == true)
      .fold(0.0, (sum, r) => sum + r.sizeMb);

  void clearSearch() {
    searchQuery.value = '';
    searchController.clear();
  }

  void setCategory(String category) {
    selectedCategory.value = category;
  }

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }

  @override
  void onInit() {
    super.onInit();
    checkAllRegions();
  }

  Future<void> checkAllRegions() async {
    for (var region in regions) {
      final downloaded = await packageService.isRegionDownloaded(region);
      downloadedMap[region.id] = downloaded;
    }
  }

  bool get isAnyDownloading =>
      downloadingMap.values.any((isDown) => isDown == true);

  MapRegion? get activeDownloadingRegion {
    for (var region in regions) {
      if (downloadingMap[region.id] == true) {
        return region;
      }
    }
    return null;
  }

  double get activeDownloadProgress {
    final active = activeDownloadingRegion;
    if (active == null) return 0.0;
    return downloadProgress[active.id] ?? 0.0;
  }

  Future<void> startDownload(MapRegion region) async {
    downloadingMap[region.id] = true;
    downloadProgress[region.id] = 0.0;

    try {
      await packageService.downloadRegionMap(
        region,
        onProgress: (progress) {
          downloadProgress[region.id] = progress;
        },
      );
      downloadedMap[region.id] = true;
      Get.snackbar(
        'Mapa Baixado',
        'O mapa de ${region.name} está pronto para uso 100% offline!',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFF1E293B),
        colorText: Colors.greenAccent,
        duration: const Duration(seconds: 4),
      );
    } catch (e) {
      // Se não estiver mais baixando, significa que foi cancelado intencionalmente
      if (downloadingMap[region.id] == true) {
        Get.snackbar(
          'Falha no Download',
          'Não foi possível baixar o mapa de ${region.name}. Verifique sua conexão.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: const Color(0xFF1E293B),
          colorText: Colors.redAccent,
        );
      }
    } finally {
      downloadingMap[region.id] = false;
      downloadProgress.remove(region.id);
    }
  }

  Future<void> cancelDownload(MapRegion region) async {
    try {
      downloadingMap[region.id] = false;
      downloadProgress.remove(region.id);
      await packageService.cancelDownload(region);
      Get.snackbar(
        'Download Cancelado',
        'O download de ${region.name} foi interrompido.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFF1E293B),
        colorText: Colors.white70,
      );
    } catch (_) {}
  }

  Future<void> deleteMap(MapRegion region) async {
    await packageService.deleteRegionMap(region);
    downloadedMap[region.id] = false;
    Get.snackbar(
      'Mapa Removido',
      'O pacote de ${region.name} foi excluído.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: const Color(0xFF1E293B),
      colorText: Colors.white,
    );
  }
}
