import 'package:material_ui/material_ui.dart';
import 'screens/pos_screen.dart';
import 'state/pos_controller.dart';
import 'theme/pos_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
