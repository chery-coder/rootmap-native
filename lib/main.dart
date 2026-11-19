import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'services/app_state.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final app = await AppState.init();
  runApp(RootMapApp(app: app));
}

class RootMapApp extends StatelessWidget {
  const RootMapApp({super.key, required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        return MaterialApp(
          title: '词根地图 RootMap',
          theme: RootMapTheme.dark,
          debugShowCheckedModeBanner: false,
          home: HomeScreen(app: app),
        );
      },
    );
  }
}
