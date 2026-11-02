import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/api/api_client.dart';
import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'features/schedule/schedule_screen.dart';
import 'store/app_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = AppStore(await SharedPreferences.getInstance())..load();
  runApp(MediRoutineApp(store: store, api: ApiClient(baseUrl: AppConfig.apiBaseUrl)));
}

class MediRoutineApp extends StatefulWidget {
  const MediRoutineApp({super.key, required this.store, required this.api});

  final AppStore store;

  /// Backend client; used by the backend-check screen and, later, the AI slice (S11).
  final ApiClient api;

  @override
  State<MediRoutineApp> createState() => _MediRoutineAppState();
}

class _MediRoutineAppState extends State<MediRoutineApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Day-rollover fix (Q5 b): also check when the app comes back to the foreground.
    _lifecycle = AppLifecycleListener(onResume: widget.store.checkDayRollover);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppStore>.value(value: widget.store),
        Provider<ApiClient>.value(value: widget.api),
      ],
      child: MaterialApp(
        title: 'MediRoutine',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          // SwiftUI `.design(.rounded)` throughout the iOS app -> bundled Nunito (pubspec.yaml).
          fontFamily: AppFonts.rounded,
          colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primaryRed),
          scaffoldBackgroundColor: AppColors.screenBackgroundLight,
        ),
        home: const ScheduleScreen(),
      ),
    );
  }
}
