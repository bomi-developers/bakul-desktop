import 'package:material_ui/material_ui.dart';
import 'screens/pos_screen.dart';
import 'services/product_image_cache_service.dart';
import 'state/pos_controller.dart';
import 'theme/pos_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Keep decoded image RAM budget compact on Windows/Desktop so product photos
  // rely primarily on persistent disk storage rather than growing unbounded in RAM.
  PaintingBinding.instance.imageCache.maximumSize = 80;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 40 << 20; // 40 MB

  // Warm disk index before first frame so cached product images appear immediately
  // after Windows shutdown/restart even when offline.
  await ProductImageCacheService.instance.init();

  runApp(const SayurSegarPosApp());
}

class SayurSegarPosApp extends StatelessWidget {
  final PosController? controller;
  final bool useDemoMode;

  const SayurSegarPosApp({
    super.key,
    this.controller,
    this.useDemoMode = false,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sayur Segar POS - Kasir Retail',
      debugShowCheckedModeBanner: false,
      theme: PosTheme.build(),
      home: PosScreen(
        controller: controller,
        useDemoMode: useDemoMode,
      ),
    );
  }
}
