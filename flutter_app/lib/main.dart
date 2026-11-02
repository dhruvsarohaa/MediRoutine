import 'package:material_ui/material_ui.dart';

import 'core/api/api_client.dart';
import 'core/config/app_config.dart';
import 'features/health/health_check_screen.dart';

void main() {
  runApp(MediRoutineApp(api: ApiClient(baseUrl: AppConfig.apiBaseUrl)));
}

class MediRoutineApp extends StatelessWidget {
  const MediRoutineApp({super.key, required this.api});

  final ApiClient api;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MediRoutine',
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFE53950))),
      home: HealthCheckScreen(api: api),
    );
  }
}
