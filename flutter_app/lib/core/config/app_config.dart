/// Build-time configuration, passed with `--dart-define`.
///
/// `API_BASE_URL` is the MediRoutine backend (Backend/server.py).
/// - Web on this PC: http://localhost:8000 (default)
/// - Android phone over USB: http://localhost:8000 after `adb reverse tcp:8000 tcp:8000` (default)
/// - Android phone over Wi-Fi: `http://PC_LAN_IP:8000`, with the backend started with `--host 0.0.0.0`
class AppConfig {
  const AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8000',
  );

  /// USB development builds can keep [apiBaseUrl] while family data still syncs.
  static const bool useFamilyBackend = bool.fromEnvironment(
    'USE_FAMILY_BACKEND',
    defaultValue: true,
  );
}
