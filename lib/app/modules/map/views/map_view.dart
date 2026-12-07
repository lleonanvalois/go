import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_map/flutter_map.dart' hide MapController;
import 'package:latlong2/latlong.dart';
import 'package:go/app/routes/app_routes.dart';
import '../controllers/map_controller.dart';
import '../../download_maps/controllers/download_maps_controller.dart';

class MapView extends GetView<MapController> {
  const MapView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Go - Navegação'),
        actions: [
          Obx(() {
            final downloadCtrl = Get.isRegistered<DownloadMapsController>()
                ? Get.find<DownloadMapsController>()
                : null;
            final isDownloading = downloadCtrl?.isAnyDownloading ?? false;

            return Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.download_for_offline_outlined),
                  tooltip: 'Gerenciar Mapas Offline',
                  onPressed: () => Get.toNamed(AppRoutes.downloadMaps),
                ),
                if (isDownloading)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(
                        color: Colors.cyanAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            );
          }),
          Obx(
            () => Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: controller.isOfflineMapActive.value
                    ? Colors.green.shade800
                    : Colors.blueGrey.shade800,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    controller.isOfflineMapActive.value
                        ? Icons.offline_pin
                        : Icons.cloud_outlined,
                    size: 16,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    controller.isOfflineMapActive.value ? 'OFFLINE' : 'ONLINE',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // Mapa principal
          FlutterMap(
            mapController: controller.flutterMapController,
            options: MapOptions(
              initialCenter: LatLng(controller.initialLat, controller.initialLon),
              initialZoom: 16.0,
              onLongPress: (tapPosition, point) => controller.setUserLocation(point),
            ),
            children: [
              Obx(() {
                if (controller.isOfflineMapActive.value &&
                    controller.offlineTileProvider != null) {
                  return TileLayer(
                    tileProvider: controller.offlineTileProvider!,
                  );
                }
                return TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.go',
                );
              }),
              // Linha do trajeto calculado
              Obx(
                () => PolylineLayer(
                  polylines: [
                    if (controller.routePoints.isNotEmpty) ...[
                      // Borda contrastante da rota viária
                      Polyline(
                        points: controller.routePoints.toList(),
                        color: const Color(0xFF0F172A),
                        strokeWidth: 8.5,
                      ),
                      // Linha principal da rota com curvas precisas
                      Polyline(
                        points: controller.routePoints.toList(),
                        color: controller.isOnlineRoute.value
                            ? Colors.cyanAccent.shade400
                            : Colors.blueAccent.shade400,
                        strokeWidth: 5.0,
                      ),
                    ],
                  ],
                ),
              ),
              // Marcadores de Origem e Destino
              Obx(
                () => MarkerLayer(
                  markers: [
                    // Marcador da localização atual do usuário
                    if (controller.userCurrentLocation.value != null)
                      Marker(
                        point: controller.userCurrentLocation.value!,
                        width: 32,
                        height: 32,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.blue.shade600,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 6,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.navigation,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    // Marcador do destino selecionado
                    if (controller.destinationPoint.value != null)
                      Marker(
                        point: controller.destinationPoint.value!,
                        width: 44,
                        height: 44,
                        child: const Icon(
                          Icons.location_on,
                          size: 44,
                          color: Colors.redAccent,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),

          // Barra Flutuante de Busca de Endereço e Mini HUD de Download
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Mini HUD de Download em Segundo Plano
                Obx(() {
                  final downloadCtrl = Get.isRegistered<DownloadMapsController>()
                      ? Get.find<DownloadMapsController>()
                      : null;
                  if (downloadCtrl == null || !downloadCtrl.isAnyDownloading) {
                    return const SizedBox.shrink();
                  }

                  final region = downloadCtrl.activeDownloadingRegion;
                  if (region == null) return const SizedBox.shrink();
                  final progress = downloadCtrl.activeDownloadProgress;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.cyanAccent.withValues(alpha: 0.3),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.4),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.cyanAccent,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Baixando mapa de ${region.name} (${(progress * 100).toInt()}%)',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => Get.toNamed(AppRoutes.downloadMaps),
                              child: const Text(
                                'VER',
                                style: TextStyle(
                                  color: Colors.cyanAccent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () => downloadCtrl.cancelDownload(region),
                              child: const Icon(
                                Icons.close_rounded,
                                color: Colors.white60,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progress > 0 ? progress : null,
                            minHeight: 4,
                            backgroundColor: Colors.white12,
                            color: Colors.cyanAccent,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                Material(
                  elevation: 6,
                  borderRadius: BorderRadius.circular(16),
                  color: Colors.grey.shade900,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    height: 52,
                    child: Row(
                      children: [
                        const Icon(Icons.search, color: Colors.blueAccent),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: controller.searchInputController,
                            onChanged: controller.onSearchChanged,
                            style: const TextStyle(color: Colors.white, fontSize: 15),
                            decoration: const InputDecoration(
                              hintText: 'Para onde vamos? Buscar endereço...',
                              hintStyle: TextStyle(color: Colors.white54, fontSize: 14),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                        Obx(() {
                          if (controller.isSearching.value) {
                            return const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.blueAccent),
                              ),
                            );
                          }
                          if (controller.searchQuery.value.isNotEmpty) {
                            return IconButton(
                              icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                              onPressed: controller.clearSearch,
                            );
                          }
                          return const SizedBox.shrink();
                        }),
                      ],
                    ),
                  ),
                ),

                // Lista Dropdown com Sugestões de Endereço
                Obx(() {
                  final query = controller.searchQuery.value.trim();
                  final isSearching = controller.isSearching.value;
                  final results = controller.searchResults;

                  if (query.length < 2) return const SizedBox.shrink();

                  // Estado de carregamento inicial sem resultados ainda
                  if (isSearching && results.isEmpty) {
                    return Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade900,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black45,
                            blurRadius: 10,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Row(
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.blueAccent),
                            ),
                          ),
                          SizedBox(width: 12),
                          Text(
                            'Buscando endereços...',
                            style: TextStyle(color: Colors.white70, fontSize: 13),
                          ),
                        ],
                      ),
                    );
                  }

                  // Estado quando nenhum resultado é encontrado
                  if (!isSearching && results.isEmpty) {
                    return Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade900,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black45,
                            blurRadius: 10,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.location_off_outlined, color: Colors.amberAccent, size: 20),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Nenhum resultado para "$query". Tente adicionar bairro ou cidade (ex: Riacho Doce Guamá).',
                              style: const TextStyle(color: Colors.white70, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return Container(
                    margin: const EdgeInsets.only(top: 8),
                    constraints: const BoxConstraints(maxHeight: 280),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade900,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black45,
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      itemCount: results.length,
                      separatorBuilder: (context, index) => Divider(
                        color: Colors.grey.shade800,
                        height: 1,
                      ),
                      itemBuilder: (context, index) {
                        final item = results[index];
                        return ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            backgroundColor: Colors.blueAccent.withValues(alpha: 0.2),
                            child: const Icon(
                              Icons.location_on_outlined,
                              color: Colors.blueAccent,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            item.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            item.address,
                            style: const TextStyle(color: Colors.white60, fontSize: 12),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: item.phone != null && item.phone!.isNotEmpty
                              ? const Icon(Icons.phone_outlined, size: 16, color: Colors.greenAccent)
                              : null,
                          onTap: () {
                            FocusScope.of(context).unfocus();
                            controller.selectDestination(item);
                          },
                        );
                      },
                    ),
                  );
                }),
              ],
            ),
          ),

          // Botão flutuante para ir até Belém
          Positioned(
            right: 16,
            bottom: 165,
            child: FloatingActionButton.small(
              heroTag: 'belem_quick_btn',
              backgroundColor: const Color(0xFF1E293B),
              foregroundColor: Colors.cyanAccent,
              tooltip: 'Ir para Belém - PA',
              onPressed: controller.teleportToBelem,
              child: const Icon(Icons.location_city_rounded),
            ),
          ),

          // Botão flutuante para centralizar no GPS
          Positioned(
            right: 16,
            bottom: 110,
            child: FloatingActionButton.small(
              heroTag: 'my_location_btn',
              backgroundColor: Colors.grey.shade900,
              foregroundColor: Colors.blueAccent,
              onPressed: () {
                if (controller.userCurrentLocation.value != null) {
                  controller.flutterMapController.move(
                    controller.userCurrentLocation.value!,
                    16.5,
                  );
                }
              },
              child: const Icon(Icons.my_location),
            ),
          ),

          // Card Inferior com Detalhes da Rota e Botão "INICIAR"
          Positioned(
            bottom: 20,
            left: 16,
            right: 16,
            child: Obx(() {
              if (controller.isCalculatingRoute.value) {
                return Card(
                  color: Colors.grey.shade900,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  child: const Padding(
                    padding: EdgeInsets.all(20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.cyanAccent),
                        ),
                        SizedBox(width: 12),
                        Text(
                          'Traçando rota viária com precisão real...',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                );
              }

              if (!controller.isRouteCalculated.value ||
                  controller.selectedDestination.value == null) {
                return const SizedBox.shrink();
              }

              final dest = controller.selectedDestination.value!;

              return Card(
                elevation: 8,
                color: Colors.grey.shade900,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.directions_car, color: Colors.cyanAccent, size: 28),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  dest.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  dest.address,
                                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: Colors.cyanAccent.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        controller.estimatedDuration.value,
                                        style: const TextStyle(
                                          color: Colors.cyanAccent,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: Colors.white12,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        controller.estimatedDistance.value,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: Colors.white10,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            controller.isOnlineRoute.value
                                                ? Icons.alt_route_rounded
                                                : Icons.offline_pin_outlined,
                                            size: 13,
                                            color: Colors.cyanAccent,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            controller.isOnlineRoute.value
                                                ? 'Ruas Reais (OSRM)'
                                                : 'Malha Offline',
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.white54),
                            onPressed: controller.clearDestination,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.greenAccent.shade700,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 4,
                          ),
                          icon: const Icon(Icons.navigation, size: 22),
                          label: const Text(
                            'INICIAR NAVEGAÇÃO',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                          onPressed: () {
                            Get.toNamed(
                              AppRoutes.navigation,
                              arguments: controller.routePoints.toList(),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
