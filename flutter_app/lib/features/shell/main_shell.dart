import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../store/app_store.dart';
import '../schedule/schedule_screen.dart';
import 'glass_dock.dart';
import 'pending_screens.dart';

/// `MainTabView` (Views/MainTabView.swift:3-114): tab content switched on `store.selectedTab`
/// with the glass dock on top. Tabs 4 and 6 both show Profile; 3 (Vault) and 5 (Family) have no
/// dock button and are reached from other screens.
class MainShell extends StatelessWidget {
  const MainShell({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    return Scaffold(
      backgroundColor: Palette.of(context).screen,
      resizeToAvoidBottomInset: false, // .ignoresSafeArea(.keyboard, edges: .bottom) (:64)
      body: Stack(
        children: [
          Positioned.fill(child: _tab(store.selectedTab)),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: GlassDock(
                selectedTab: store.selectedTab,
                onSelect: (t) => store.selectedTab = t,
                onScan: () => ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(const SnackBar(content: Text('AI Prescription Scanner arrives in slice S12 of the port.'))),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// `switch store.selectedTab` (:11-55).
  Widget _tab(int tab) {
    switch (tab) {
      case 1:
        return const ScheduleScreen();
      case 2:
        return const PendingTab(title: 'Doctor Consultations', icon: Icons.medical_services_outlined, slice: 'S6', swiftFile: 'DoctorAppointmentsView.swift');
      case 3:
        return const PendingTab(title: 'Medical History Vault', icon: Icons.folder_outlined, slice: 'S6', swiftFile: 'MedicalHistoryVaultView.swift');
      case 4:
      case 6:
        return const ProfilePendingTab();
      case 5:
        return const PendingTab(title: 'Family Members', icon: Icons.groups_outlined, slice: 'S8', swiftFile: 'FamilySyncView.swift');
      case 0:
      default:
        return const PendingTab(title: 'Home', icon: Icons.home_rounded, slice: 'S4', swiftFile: 'HomeDashboardView.swift');
    }
  }
}
