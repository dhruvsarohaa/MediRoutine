import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/api/api_client.dart';
import 'core/config/app_config.dart';
import 'core/config/launch_options.dart';
import 'core/platform/reminder_alert.dart';
import 'core/platform/reminders.dart';
import 'core/platform/reminders_android.dart';
import 'core/platform/reminders_web.dart';
import 'core/sync/firestore_sync_service.dart';
import 'core/sync/sync_service.dart';
import 'core/theme/app_theme.dart';
import 'features/notifications/in_tab_reminder_prompt.dart';
import 'features/schedule/add_medicine_sheet.dart';
import 'features/emergency/emergency_sheet.dart';
import 'features/shell/main_shell.dart';
import 'features/shell/splash_screen.dart';
import 'firebase_options.dart';
import 'store/app_store.dart';

final GlobalKey<NavigatorState> _appNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const launch = LaunchOptions.fromEnvironment();
  final store = AppStore(await SharedPreferences.getInstance())..load();
  launch.applyTo(store);
  final ReminderService reminders = kIsWeb
      ? InTabReminderService()
      : defaultTargetPlatform == TargetPlatform.android
      ? AndroidReminderService()
      : NoopReminderService();
  await store.attachReminders(
    reminders,
    onDue: (due) {
      final foreground =
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
      if (foreground) {
        unawaited(
          playReminderAlert(
            due.medicineName,
            store.currentLanguage,
            // Android's notification channel provides the sound, including for
            // scheduled reminders; do not add a second in-app chime here.
            playChime:
                kIsWeb || defaultTargetPlatform != TargetPlatform.android,
          ),
        );
      }
      if (kIsWeb) {
        final context = _appNavigatorKey.currentContext;
        if (context != null) unawaited(showInTabReminderPrompt(context, due));
      }
    },
  );
  final api = ApiClient(baseUrl: AppConfig.apiBaseUrl);
  await _attachFamilySync(store, api);
  // After sync is attached, so the sample family is also deleted from the family's cloud copy.
  store.removeDemoFamilyOnce();
  runApp(
    MediRoutineApp(
      store: store,
      api: api,
      launch: launch,
      navigatorKey: _appNavigatorKey,
    ),
  );
}

/// Family sync runs on Firebase, configured for Android only. Anywhere else (web) or when Firebase
/// cannot start, the app works as before and the Family Sync sheet says it is unavailable.
Future<void> _attachFamilySync(AppStore store, ApiClient api) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    final SyncService sync = FirestoreSyncService(
      await SharedPreferences.getInstance(),
    );
    await store.attachSync(sync);
    // Backend over the laptop's tunnel: use the address the family publishes, and prove who we are.
    api.authToken = () async => FirebaseAuth.instance.currentUser?.getIdToken();
    void useBackend() {
      final url = sync.backendUrl;
      if (url != null) api.baseUrl = url;
    }

    sync.addListener(useBackend);
    useBackend();
  } on Object catch (e) {
    debugPrint('Family sync unavailable: $e');
  }
}

/// Bouncing, momentum scrolling everywhere (iOS feel), without the Android overscroll glow.
class _SmoothScroll extends MaterialScrollBehavior {
  const _SmoothScroll();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}

/// `MediRoutineApp` (MediRoutineApp.swift): splash, then `MainTabView`; colour scheme forced by
/// `store.isDarkMode` (`.preferredColorScheme`, :19).
class MediRoutineApp extends StatefulWidget {
  const MediRoutineApp({
    super.key,
    required this.store,
    required this.api,
    this.launch = const LaunchOptions(),
    this.navigatorKey,
  });

  final AppStore store;

  /// Backend client; used by the backend-check screen and, later, the AI slice (S11).
  final ApiClient api;
  final LaunchOptions launch;
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  State<MediRoutineApp> createState() => _MediRoutineAppState();
}

class _MediRoutineAppState extends State<MediRoutineApp> {
  late final AppLifecycleListener _lifecycle;
  late bool _splashFinished =
      widget.launch.noSplash; // -noSplash (MediRoutineApp.swift:6)
  late final _navigatorKey = widget.navigatorKey ?? GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    // Day-rollover fix (Q5 b): also check when the app comes back to the foreground.
    _lifecycle = AppLifecycleListener(onResume: _onResume);
    if (_splashFinished) _openLaunchSheets();
  }

  void _onResume() {
    widget.store.checkDayRollover(notify: false);
    unawaited(widget.store.refreshReminders());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _finishSplash() {
    setState(() => _splashFinished = true);
    _openLaunchSheets();
  }

  /// Launch sheets: SOS takes priority over Add Medicine when both flags are set.
  void _openLaunchSheets() {
    if (!widget.launch.addMedicine && !widget.launch.sos) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _navigatorKey.currentState?.overlay?.context;
      if (ctx != null) {
        if (widget.launch.sos) {
          showEmergencyHelp(ctx);
        } else {
          showAddMedicineSheet(ctx);
        }
      }
    });
  }

  static ThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    return ThemeData(
      brightness: brightness,
      // SwiftUI `.design(.rounded)` throughout the iOS app -> bundled Nunito (pubspec.yaml).
      fontFamily: AppFonts.rounded,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primaryRed,
        brightness: brightness,
      ),
      scaffoldBackgroundColor: dark
          ? AppColors.screenBackgroundDark
          : AppColors.screenBackgroundLight,
      // Smooth page pushes: the package's fade-forwards transition (verified in material_ui 1.9.0).
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppStore>.value(value: widget.store),
        Provider<ApiClient>.value(value: widget.api),
      ],
      child: Selector<AppStore, bool>(
        selector: (_, s) => s.isDarkMode,
        builder: (context, isDark, _) => MaterialApp(
          navigatorKey: _navigatorKey,
          title: 'MediRoutine',
          debugShowCheckedModeBanner: false,
          theme: _theme(Brightness.light),
          darkTheme: _theme(Brightness.dark),
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
          scrollBehavior: const _SmoothScroll(),
          home: AnimatedSwitcher(
            duration: const Duration(
              milliseconds: 500,
            ), // .easeInOut(duration: 0.5) (SplashScreenView:88)
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: ScaleTransition(
                scale: Tween(begin: 0.98, end: 1.0).animate(anim),
                child: child,
              ),
            ),
            child: _splashFinished
                ? const MainShell(key: ValueKey('main'))
                : SplashScreen(
                    key: const ValueKey('splash'),
                    onFinished: _finishSplash,
                  ),
          ),
        ),
      ),
    );
  }
}
