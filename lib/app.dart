import 'package:material_ui/material_ui.dart';
import 'package:owvra/core/constants/app_strings.dart';
import 'package:owvra/core/theme/app_theme.dart';
import 'package:owvra/features/library/presentation/library_screen.dart';

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: AppStrings.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        home: const LibraryScreen(),
      );
}
