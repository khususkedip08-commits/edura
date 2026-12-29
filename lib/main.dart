import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'core/constants.dart';
import 'core/theme.dart';
import 'core/widgets.dart';
import 'screens/auth/auth_screen.dart';
import 'screens/main_shell.dart';
import 'state/app_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);
  final controller = AppController();
  await controller.initialize();
  runApp(EduraApp(controller: controller));
}

class EduraApp extends StatelessWidget {
  final AppController controller;

  const EduraApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: controller,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          return MaterialApp(
            title: EduraConstants.appName,
            debugShowCheckedModeBanner: false,
            theme: EduraTheme.light(),
            darkTheme: EduraTheme.dark(),
            themeMode: controller.themeMode,
            home: !controller.initialized
                ? const Scaffold(
                    body: LoadingStateView(message: 'Menyiapkan EDURA...'),
                  )
                : (controller.isLoggedIn ? const MainShell() : const AuthScreen()),
          );
        },
      ),
    );
  }
}
