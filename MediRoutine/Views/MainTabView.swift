import SwiftUI

struct MainTabView: View {
    @EnvironmentObject var store: DataStore
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        ZStack(alignment: .bottom) {
            // Main Screen Content Area
            Group {
                switch store.selectedTab {
                case 0:
                    NavigationView {
                        HomeDashboardView()
                            .navigationBarHidden(true)
                    }
                    .navigationViewStyle(StackNavigationViewStyle())
                    
                case 1:
                    NavigationView {
                        MedicineScheduleView()
                            .navigationBarHidden(true)
                    }
                    .navigationViewStyle(StackNavigationViewStyle())
                    
                case 2:
                    NavigationView {
                        DoctorAppointmentsView()
                            .navigationBarHidden(true)
                    }
                    .navigationViewStyle(StackNavigationViewStyle())
                    
                case 3:
                    NavigationView {
                        MedicalHistoryVaultView()
                            .navigationBarHidden(true)
                    }
                    .navigationViewStyle(StackNavigationViewStyle())
                    
                case 4, 6:
                    NavigationView {
                        ProfileView()
                            .navigationBarHidden(true)
                    }
                    .navigationViewStyle(StackNavigationViewStyle())
                    
                case 5:
                    NavigationView {
                        FamilySyncView()
                            .navigationBarHidden(true)
                    }
                    .navigationViewStyle(StackNavigationViewStyle())
                    
                default:
                    HomeDashboardView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            
            // MARK: - Proper Bottom Navigation Dock with Protruding 3D AI Scan Button
            LiquidGlassBottomDock(selectedTab: $store.selectedTab)
                .environmentObject(store)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .sheet(isPresented: $store.showingAddMedicineSheet) {
            AddMedicineView()
                .environmentObject(store)
        }
        .sheet(isPresented: $store.showingPrescriptionScanner) {
            AIPrescriptionScannerView()
                .environmentObject(store)
        }
        .sheet(isPresented: $store.showingPulseScanner) {
            BiometricPulseScannerView()
                .environmentObject(store)
        }
        .sheet(isPresented: $store.showingSOSSheet) {
            EmergencyHelpView()
                .environmentObject(store)
        }
        .sheet(isPresented: $store.showingLanguageSheet) {
            LanguageSelectionView()
                .environmentObject(store)
        }
        .sheet(isPresented: $store.showingNotificationCenter) {
            NotificationCenterView()
                .environmentObject(store)
        }
        .sheet(isPresented: $store.showingGovtSchemesSheet) {
            GovtHealthSchemesView()
                .environmentObject(store)
        }
        .sheet(isPresented: $store.showingInsuranceVaultSheet) {
            HealthInsuranceVaultView()
                .environmentObject(store)
        }
        .sheet(isPresented: $store.showingMedicineSavingsSheet) {
            MedicineSavingsGuideView()
                .environmentObject(store)
        }
        .sheet(isPresented: $store.showingDietPlanSheet) {
            DietPlanView()
                .environmentObject(store)
        }
        .sheet(isPresented: $store.showingVoiceAssistantSheet) {
            VoiceHealthAssistantView()
                .environmentObject(store)
        }
        .sheet(isPresented: $store.showingWristbandSheet) {
            SmartWristbandConnectionView()
                .environmentObject(store)
        }
    }
}

// MARK: - Authentic Liquid Glass Bottom Navigation Bar with Protruding 3D AI Scan
struct LiquidGlassBottomDock: View {
    @EnvironmentObject var store: DataStore
    @Environment(\.colorScheme) var colorScheme
    @Binding var selectedTab: Int
    
    var body: some View {
        ZStack(alignment: .top) {
            // MARK: - 1. The Dock Navigation Bar (Background & borders sit below the center button)
            HStack(spacing: 0) {
                // Tab 0: Home
                SleekDockTabButton(
                    title: "Home",
                    icon: "house.fill",
                    isSelected: selectedTab == 0
                ) {
                    selectedTab = 0
                }
                
                // Tab 1: Schedule
                SleekDockTabButton(
                    title: "Schedule",
                    icon: "calendar",
                    isSelected: selectedTab == 1
                ) {
                    selectedTab = 1
                }
                
                // Reserved Space for Protruding Center Button (Transparent gap)
                Color.clear
                    .frame(width: 76, height: 48)
                
                // Tab 2: Doctors
                SleekDockTabButton(
                    title: "Doctors",
                    icon: "stethoscope",
                    isSelected: selectedTab == 2 || selectedTab == 3
                ) {
                    selectedTab = 2
                }
                
                // Tab 6: Profile & Health Tracker
                SleekDockTabButton(
                    title: "Profile",
                    icon: "person.crop.circle.fill",
                    isSelected: selectedTab == 4 || selectedTab == 5 || selectedTab == 6
                ) {
                    selectedTab = 6
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .liquidGlassDockBackground(cornerRadius: 30)
            
            // MARK: - 2. CENTER 3D BLUISH PROTRUDING BUTTON (Rendered strictly ON TOP of dock to eliminate any cutting line)
            CenterScanButton(store: store)
                .offset(y: -22)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
    }
}

// MARK: - Center AI Scan Button
// Same language as the app's other primary actions: a crimson gradient orb (SOS pill, Next Medicine card)
// seated in a collar made of the dock's own glass, so the button reads as part of the dock.
struct CenterScanButton: View {
    @ObservedObject var store: DataStore
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        Button(action: {
            HapticManager.shared.impact(style: .medium)
            store.showingPrescriptionScanner = true
        }) {
            VStack(spacing: 1) {
                ZStack {
                    // Bright coral-crimson orb. Lighter than heroRedGradient, whose deep bottom stop
                    // looks too dark at this small size.
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 255/255, green: 112/255, blue: 132/255),
                                    Color(red: 242/255, green: 62/255, blue: 92/255)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 50, height: 50)
                        .shadow(color: AppTheme.primaryRed.opacity(0.28), radius: 8, x: 0, y: 4)

                    // Soft top sheen + fine white rim, matching the Ask Voice orb
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.22), Color.clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                        .frame(width: 50, height: 50)
                    Circle()
                        .stroke(Color.white.opacity(0.55), lineWidth: 1)
                        .frame(width: 50, height: 50)

                    Image(systemName: "doc.viewfinder")
                        .font(.system(size: 21, weight: .bold))
                        .foregroundColor(.white)
                }
                .frame(width: 62, height: 62)
                .modifier(DockGlassCollar(colorScheme: colorScheme))

                Text("Scan")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundColor(AppTheme.primaryRed)
                    .lineLimit(1)
            }
            .frame(width: 76)
            .contentShape(Rectangle())
        }
        .buttonStyle(ScanPressStyle())
        .accessibilityLabel("AI Scan")
        .zIndex(10)
    }
}

/// Circular collar built from the dock's own material and edge highlight (see LiquidGlassDockBackgroundModifier).
private struct DockGlassCollar: ViewModifier {
    let colorScheme: ColorScheme

    private var rim: some View {
        Circle()
            .stroke(
                LinearGradient(
                    colors: [
                        Color.white.opacity(colorScheme == .dark ? 0.38 : 0.85),
                        Color.white.opacity(colorScheme == .dark ? 0.08 : 0.22),
                        Color.clear
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 1.2
            )
    }

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular, in: Circle())
                .overlay(rim)
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.42 : 0.10), radius: 12, x: 0, y: -2)
        } else {
            content
                .background(
                    Circle().fill(
                        colorScheme == .dark
                            ? Color(red: 20/255, green: 26/255, blue: 42/255).opacity(0.85)
                            : Color.white.opacity(0.90)
                    )
                )
                .background(Circle().fill(.ultraThinMaterial))
                .overlay(rim)
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.10), radius: 12, x: 0, y: -2)
        }
    }
}

/// Gentle spring press: the only motion on the button, so nothing animates while idle.
private struct ScanPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1.0)
            .animation(.spring(response: 0.28, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Sleek Dock Tab Button with Standard Apple Typography
struct SleekDockTabButton: View {
    @Environment(\.colorScheme) var colorScheme
    let title: String
    let icon: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: {
            HapticManager.shared.impact(style: .light)
            withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                action()
            }
        }) {
            VStack(spacing: 3) {
                ZStack {
                    if isSelected {
                        Capsule()
                            .fill(AppTheme.primaryRed.opacity(colorScheme == .dark ? 0.22 : 0.12))
                            .frame(width: 42, height: 26)
                            .transition(.scale.combined(with: .opacity))
                    }
                    
                    Image(systemName: icon)
                        .font(.system(size: 18, weight: isSelected ? .bold : .medium))
                        .foregroundColor(isSelected ? AppTheme.primaryRed : Color.secondary)
                }
                .frame(height: 26)
                
                Text(title)
                    .font(.system(size: 10, weight: isSelected ? .bold : .medium, design: .rounded))
                    .foregroundColor(isSelected ? AppTheme.primaryRed : Color.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }
}
