import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'app/routes/app_pages.dart';
import 'app/routes/app_routes.dart';
import 'app/modules/download_maps/controllers/download_maps_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  Get.put<DownloadMapsController>(DownloadMapsController(), permanent: true);
  runApp(
    GetMaterialApp(
      title: "go",
      initialRoute: AppRoutes.map,
      getPages: AppPages.pages,
    ),
  );
}
