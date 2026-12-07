import 'package:get/get.dart';
import '../controllers/download_maps_controller.dart';

class DownloadMapsBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<DownloadMapsController>()) {
      Get.put<DownloadMapsController>(DownloadMapsController(), permanent: true);
    }
  }
}
