import 'package:material_ui/material_ui.dart';
import 'screens/pos_screen.dart';
import 'theme/pos_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BakulSayurPosApp());
}

class BakulSayurPosApp extends StatelessWidget {
  const BakulSayurPosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sayur Segar POS - Kasir Retail',
      debugShowCheckedModeBanner: false,
      theme: PosTheme.build(),
      home: const PosScreen(),
    );
  }
}
