import SwiftUI

struct HomeDashboardView: View {
    @EnvironmentObject var store: DataStore
    @Environment(\.colorScheme) var colorScheme
    @State private var showingTakeNowAlert = false
    @State private var takenDoseName = ""
    @State private var pulseHeroHalo = false
    @State private var filterStatus: Int = 0 // 0: All, 1: Pending, 2: Taken
    @State private var showingRefillSheet = false
    @State private var selectedMedForRefill: Medicine?
    
    var filteredDoses: [ScheduledDose] {
        switch filterStatus {
        case 1:
            return store.todaySchedule.filter { !$0.isTaken }
        case 2:
            return store.todaySchedule.filter { $0.isTaken }
        default:
            return store.todaySchedule
        }
    }
    
    // Check if any medicine is low on stock or expiring soon
    var criticalMedicineAlert: Medicine? {
        store.medicines.first(where: { $0.isLowStock || $0.isExpiringSoon })
    }
    
    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    // MARK: - Top Header & Profile Bar (Refined & Compact)
                    HStack(alignment: .center) {
                        // Profile Avatar & Greeting
                        Button(action: {
                            HapticManager.shared.impact(style: .light)
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                                store.selectedTab = 6
                            }
                        }) {
                            HStack(spacing: 10) {
                                ZStack {
                                    Circle()
                                        .fill(
                                            LinearGradient(
                                                colors: [AppTheme.primaryRed, AppTheme.quantumPurple],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .frame(width: 40, height: 40)
                                        .overlay(
                                            Circle()
                                                .stroke(Color.white.opacity(0.7), lineWidth: 1.2)
                                        )
                                        .shadow(color: AppTheme.primaryRed.opacity(0.3), radius: 6, x: 0, y: 3)
                                    
                                    Image(systemName: "person.crop.circle.fill")
                                        .font(.system(size: 24, weight: .semibold))
                                        .foregroundColor(.white)
                                }
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 5) {
                                        Text("\(store.greeting()),")
                                            .font(.system(size: 12, weight: .medium, design: .rounded))
                                            .foregroundColor(.secondary)
                                        
                                        HStack(spacing: 3) {
                                            Circle()
                                                .fill(AppTheme.neonGreen)
                                                .frame(width: 5, height: 5)
                                            Text("LIVE")
                                                .font(.system(size: 9, weight: .heavy, design: .rounded))
                                                .foregroundColor(AppTheme.neonGreen)
                                        }
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1.5)
                                        .background(Capsule().fill(AppTheme.neonGreen.opacity(0.12)))
                                    }
                                    
                                    Text(store.userName)
                                        .font(.system(size: 19, weight: .bold, design: .rounded))
                                        .foregroundColor(.primary)
                                    
                                    Text(store.tr("Stay healthy, stay happy!"))
                                        .font(.system(size: 11, weight: .medium, design: .rounded))
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        .buttonStyle(PlainButtonStyle())
                        
                        Spacer()
                        
                        // Quick Action Control Center
                        HStack(spacing: 6) {
                            // Dedicated SOS Button on Home Page
                            Button(action: {
                                HapticManager.shared.notification(type: .warning)
                                store.showingSOSSheet = true
                            }) {
                                HStack(spacing: 3) {
                                    Image(systemName: "cross.circle.fill")
                                        .font(.system(size: 11, weight: .bold))
                                    Text("SOS")
                                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                                }
                                .foregroundColor(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule()
                                        .fill(AppTheme.heroRedGradient)
                                        .shadow(color: AppTheme.primaryRed.opacity(0.35), radius: 5, x: 0, y: 2)
                                )
                            }
                            
                            // Regional Language Selector
                            Button(action: {
                                HapticManager.shared.impact(style: .light)
                                store.showingLanguageSheet = true
                            }) {
                                HStack(spacing: 4) {
                                    Image(systemName: "globe.asia.australia.fill")
                                        .font(.system(size: 11))
                                    Text(store.currentLanguage.shortLabel)
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                }
                                .foregroundColor(AppTheme.primaryRed)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .liquidGlass(cornerRadius: 14, accentColor: AppTheme.primaryRed, elevation: 2)
                            }
                            
                            // Notification Bell
                            Button(action: {
                                HapticManager.shared.impact(style: .light)
                                store.showingNotificationCenter = true
                            }) {
                                ZStack(alignment: .topTrailing) {
                                    Circle()
                                        .fill(colorScheme == .dark ? Color(red: 22/255, green: 28/255, blue: 44/255).opacity(0.85) : Color.white.opacity(0.90))
                                        .frame(width: 34, height: 34)
                                        .overlay(
                                            Circle().stroke(Color.white.opacity(colorScheme == .dark ? 0.25 : 0.75), lineWidth: 1)
                                        )
                                        .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 1)
                                    
                                    Image(systemName: "bell.badge.fill")
                                        .font(.system(size: 14))
                                        .foregroundColor(AppTheme.primaryRed)
                                        .frame(width: 34, height: 34)
                                    
                                    if store.unreadNotificationsCount > 0 {
                                        Text("\(store.unreadNotificationsCount)")
                                            .font(.system(size: 8, weight: .heavy, design: .rounded))
                                            .foregroundColor(.white)
                                            .frame(width: 14, height: 14)
                                            .background(Circle().fill(AppTheme.primaryRed))
                                            .offset(x: 1, y: -1)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    
                    // MARK: - Animated Live Heartbeat ECG Banner (Realistic Lub-Dub & Clinical Wave)
                    HomeLiveHeartbeatCard()
                    
                    // MARK: - Slim Medicine Low Stock / Expiry Alert (Compact Strip)
                    if let critMed = criticalMedicineAlert {
                        HStack(spacing: 8) {
                            Image(systemName: critMed.isLowStock ? "exclamationmark.triangle.fill" : "hourglass.bottomhalf.filled")
                                .foregroundColor(critMed.isLowStock ? AppTheme.alertOrange : AppTheme.primaryRed)
                                .font(.system(size: 11, weight: .bold))
                            
                            Text("\(critMed.name): \(critMed.isLowStock ? "\(critMed.stockCount) pills left" : critMed.expiryStatusString)")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundColor(.primary)
                                .lineLimit(1)
                            
                            Spacer()
                            
                            Button(action: {
                                store.refillMedicine(medicineId: critMed.id, amount: 30)
                            }) {
                                Text("+30 Refill")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(critMed.isLowStock ? AppTheme.alertOrange : AppTheme.primaryRed))
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(
                            Capsule().fill((critMed.isLowStock ? AppTheme.alertOrange : AppTheme.primaryRed).opacity(0.12))
                        )
                        .overlay(
                            Capsule().stroke((critMed.isLowStock ? AppTheme.alertOrange : AppTheme.primaryRed).opacity(0.25), lineWidth: 1)
                        )
                        .padding(.horizontal, 16)
                    }
                    
                    // MARK: - Hero "Next Medicine" Card (Compact & Refined)
                    if let next = store.nextMedicine(), !store.todaySchedule.allSatisfy({ $0.isTaken }) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .center) {
                                HStack(spacing: 10) {
                                    ZStack {
                                        Circle()
                                            .fill(Color.white.opacity(0.18))
                                            .frame(width: 42, height: 42)
                                            .overlay(Circle().stroke(Color.white.opacity(0.5), lineWidth: 1))
                                            .scaleEffect(pulseHeroHalo ? 1.05 : 0.97)
                                            .animation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true), value: pulseHeroHalo)
                                        
                                        Image(systemName: "pill.fill")
                                            .font(.system(size: 20))
                                            .foregroundColor(.white)
                                    }
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 5) {
                                            Text(store.tr("Next Medicine").uppercased())
                                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                                .foregroundColor(.white.opacity(0.9))
                                            
                                            Text("• \(next.assignedMemberName)")
                                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                                .foregroundColor(.white.opacity(0.85))
                                        }
                                        
                                        Text(next.medicineName)
                                            .font(.system(size: 18, weight: .bold, design: .rounded))
                                            .foregroundColor(.white)
                                        
                                        Text(next.doseDescription)
                                            .font(.system(size: 12, weight: .medium, design: .rounded))
                                            .foregroundColor(.white.opacity(0.92))
                                    }
                                }
                                
                                Spacer()
                            }
                            
                            Divider()
                                .background(Color.white.opacity(0.25))
                            
                            HStack {
                                HStack(spacing: 5) {
                                    Image(systemName: "clock.fill")
                                        .font(.system(size: 12))
                                    Text(next.timeString)
                                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                                }
                                .foregroundColor(.white)
                                
                                Spacer()
                                
                                Button(action: {
                                    store.toggleDoseTaken(doseId: next.id)
                                    takenDoseName = next.medicineName
                                    showingTakeNowAlert = true
                                }) {
                                    HStack(spacing: 4) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 13))
                                        Text(store.tr("Take Now"))
                                            .font(.system(size: 12, weight: .bold, design: .rounded))
                                    }
                                    .foregroundColor(AppTheme.primaryRed)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 7)
                                    .background(
                                        Capsule()
                                            .fill(Color.white)
                                            .shadow(color: Color.black.opacity(0.15), radius: 4, x: 0, y: 2)
                                    )
                                }
                            }
                        }
                        .padding(14)
                        .background(
                            ZStack {
                                // The shadow sits on the static, opaque fill rather than the whole stack so the
                                // looping sweep below doesn't force the blurred shadow to re-render every frame.
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(AppTheme.heroRedGradient)
                                    .shadow(color: AppTheme.primaryRed.opacity(0.40), radius: 12, x: 0, y: 5)
                                
                                // MARK: - Diagonal Sweep Animation from Top-Left to Bottom-Right
                                UpcomingContainerDiagonalSweepAnimation()
                                
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(
                                        LinearGradient(
                                            colors: [Color.white.opacity(0.75), Color.white.opacity(0.20)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ),
                                        lineWidth: 1.2
                                    )
                            }
                        )
                        .padding(.horizontal, 16)
                    } else {
                        // Celebration All Taken Card
                        HStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(AppTheme.neonGreen.opacity(0.2))
                                    .frame(width: 40, height: 40)
                                
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 22))
                                    .foregroundColor(AppTheme.neonGreen)
                            }
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text("All Doses Completed!")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                    .foregroundColor(.primary)
                                
                                Text("100% adherence score achieved for today.")
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                        }
                        .padding(12)
                        .liquidGlass(cornerRadius: 16, accentColor: AppTheme.neonGreen, elevation: 3)
                        .padding(.horizontal, 16)
                    }
                    
                    // MARK: - Core Quick Navigation: 4 SQUARE CARDS IN ONE ROW
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Featured Services")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundColor(.primary)
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        
                        HStack(spacing: 10) {
                            // Square 1: Govt Healthcare Schemes (Ayushman Bharat, PMBJP, ABHA)
                            SleekSquareFeatureCard(
                                title: "Govt Schemes",
                                subtitle: "Ayushman & More",
                                systemImage: "building.columns.fill",
                                accentColor: Color(red: 245/255, green: 158/255, blue: 11/255)
                            ) {
                                store.showingGovtSchemesSheet = true
                            }
                            
                            // Square 2: Medical History Vault
                            SleekSquareFeatureCard(
                                title: "Med Vault",
                                subtitle: "\(store.medicalDocuments.count) Records",
                                systemImage: "folder.fill",
                                accentColor: AppTheme.infoBlue
                            ) {
                                store.selectedTab = 3
                            }
                            
                            // Square 3: Family Care Circle
                            SleekSquareFeatureCard(
                                title: "Family Sync",
                                subtitle: "\(store.familyMembers.count) Profiles",
                                systemImage: "person.2.fill",
                                accentColor: AppTheme.quantumPurple
                            ) {
                                store.selectedTab = 5
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    
                    // MARK: - Smart Health & Savings Services: 4 SQUARE CARDS IN ONE ROW
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Health & Savings")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundColor(.primary)
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        
                        HStack(spacing: 10) {
                            // Square 1: Health Insurance Vault & e-Card
                            SleekSquareFeatureCard(
                                title: "Insurance",
                                subtitle: "\(store.insurancePolicies.count) Policies",
                                systemImage: "shield.lefthalf.filled",
                                accentColor: AppTheme.cyberCyan
                            ) {
                                store.showingInsuranceVaultSheet = true
                            }
                            
                            // Square 2: Save on Meds (Jan Aushadhi Generic Savings)
                            SleekSquareFeatureCard(
                                title: "Save on Meds",
                                subtitle: "Save Up to 85%",
                                systemImage: "tag.fill",
                                accentColor: AppTheme.neonGreen
                            ) {
                                store.showingMedicineSavingsSheet = true
                            }
                            
                            // Square 3: Clinical Diet & Nutrition Plan
                            SleekSquareFeatureCard(
                                title: "Diet Plan",
                                subtitle: "Low GI Meals",
                                systemImage: "fork.knife",
                                accentColor: AppTheme.alertOrange
                            ) {
                                store.showingDietPlanSheet = true
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    
                    // MARK: - Today's Schedule Section (Heading & Cards Visible on Initial Load!)
                    VStack(spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(store.tr("Today's Schedule"))
                                    .font(.system(size: 17, weight: .bold, design: .rounded))
                                    .foregroundColor(.primary)
                                
                                Text("\(store.todaySchedule.filter { $0.isTaken }.count) of \(store.todaySchedule.count) completed")
                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            Button(action: {
                                HapticManager.shared.impact(style: .light)
                                store.selectedTab = 1
                            }) {
                                HStack(spacing: 3) {
                                    Text(store.tr("View All"))
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 10, weight: .bold))
                                }
                                .foregroundColor(AppTheme.primaryRed)
                            }
                        }
                        
                        // Filter Status Capsule (All / Pending / Taken)
                        HStack(spacing: 6) {
                            FilterStatusButton(title: "All (\(store.todaySchedule.count))", isSelected: filterStatus == 0) {
                                filterStatus = 0
                            }
                            FilterStatusButton(title: "Pending (\(store.todaySchedule.filter { !$0.isTaken }.count))", isSelected: filterStatus == 1) {
                                filterStatus = 1
                            }
                            FilterStatusButton(title: "Taken (\(store.todaySchedule.filter { $0.isTaken }.count))", isSelected: filterStatus == 2) {
                                filterStatus = 2
                            }
                            Spacer()
                        }
                        
                        // List of today's doses
                        LazyVStack(spacing: 10) {
                            if filteredDoses.isEmpty {
                                Text("No medications match this filter.")
                                    .font(.system(size: 13, weight: .medium, design: .rounded))
                                    .foregroundColor(.secondary)
                                    .padding(.vertical, 20)
                            } else {
                                ForEach(filteredDoses) { dose in
                                    SleekLiquidDoseRowCard(
                                        dose: dose,
                                        associatedMedicine: store.medicines.first(where: { $0.id == dose.medicineId }),
                                        onToggle: {
                                            store.toggleDoseTaken(doseId: dose.id)
                                        }
                                    )
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    
                    Spacer()
                        .frame(height: 165) // Leaves room so the floating Ask Voice pill never covers the last dose row
                }
            }
            
            // MARK: - Floating Ask Voice Button (glassmorphic, floats above the dock)
            AskVoiceFloatingButton {
                HapticManager.shared.impact(style: .medium)
                store.showingVoiceAssistantSheet = true
            }
            .padding(.trailing, 20)
            .padding(.bottom, 96) // Safely floats above the bottom navigation dock
        }
        .navigationTitle(store.tr("Dashboard"))
        .navigationBarHidden(true)
        .alert(store.tr("Dose Confirmed"), isPresented: $showingTakeNowAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("\(takenDoseName) marked as successfully taken.")
        }
    }
}

// MARK: - Sleek Square Feature Card (3 in One Row)
struct SleekSquareFeatureCard: View {
    @Environment(\.colorScheme) var colorScheme
    let title: String
    let subtitle: String
    let systemImage: String
    let accentColor: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: {
            HapticManager.shared.impact(style: .medium)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                action()
            }
        }) {
            VStack(spacing: 5) {
                ZStack {
                    Circle()
                        .fill(accentColor.opacity(colorScheme == .dark ? 0.22 : 0.14))
                        .frame(width: 34, height: 34)
                    
                    Image(systemName: systemImage)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(accentColor)
                }
                
                VStack(spacing: 1) {
                    Text(title)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    
                    Text(subtitle)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .frame(height: 82)
            .liquidGlass(cornerRadius: 16, accentColor: accentColor, elevation: 3)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Ask Voice Floating Button (glassmorphic pill)
struct AskVoiceFloatingButton: View {
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    let action: () -> Void
    
    @State private var breathing = false
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                // Gradient orb holding the animated waveform
                ZStack {
                    Circle()
                        .fill(AppTheme.quantumPurpleGradient)
                        .frame(width: 38, height: 38)
                        .shadow(color: AppTheme.quantumPurple.opacity(0.55), radius: 8, x: 0, y: 3)
                    
                    Circle()
                        .stroke(Color.white.opacity(0.55), lineWidth: 1)
                        .frame(width: 38, height: 38)
                    
                    Image(systemName: "waveform")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                        .symbolEffect(.variableColor.iterative, options: .repeating, isActive: !reduceMotion)
                }
                
                VStack(alignment: .leading, spacing: 1) {
                    Text("Ask Voice")
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .foregroundColor(.primary)
                    Text("AI Health Chat")
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .foregroundColor(.secondary)
                }
            }
            .padding(.leading, 8)
            .padding(.trailing, 16)
            .padding(.vertical, 8)
            .background(
                ZStack {
                    // Frosted glass base
                    Capsule().fill(.ultraThinMaterial)
                    // Soft purple-to-cyan tint
                    Capsule().fill(
                        LinearGradient(
                            colors: [
                                AppTheme.quantumPurple.opacity(colorScheme == .dark ? 0.28 : 0.20),
                                AppTheme.cyberCyan.opacity(colorScheme == .dark ? 0.16 : 0.10)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    // Top-left specular highlight
                    Capsule().fill(
                        LinearGradient(
                            colors: [Color.white.opacity(colorScheme == .dark ? 0.16 : 0.45), Color.clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                }
                // Shadow on the static capsule only, so the animated waveform and breathing halo
                // don't make the material + shadow re-render on every frame.
                .shadow(color: AppTheme.quantumPurple.opacity(0.35), radius: 14, x: 0, y: 8)
            )
            .overlay(
                Capsule().stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? 0.55 : 0.95),
                            AppTheme.quantumPurple.opacity(0.35),
                            AppTheme.cyberCyan.opacity(0.45)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.2
                )
            )
            // Breathing halo: animating only scale/opacity keeps this on the GPU compositor
            // (animating a shadow radius would re-render the blurred shadow every frame).
            .background(
                Capsule()
                    .stroke(AppTheme.quantumPurple.opacity(0.45), lineWidth: 2)
                    .scaleEffect(breathing ? 1.14 : 1.0)
                    .opacity(breathing ? 0 : 0.7)
            )
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel("Ask Voice")
        .accessibilityHint("Opens the AI voice health assistant")
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeOut(duration: 2.0).repeatForever(autoreverses: false)) {
                breathing = true
            }
        }
    }
}

// MARK: - Sleek Feature Row Card (Full Width Compatibility)
struct SleekFeatureRowCard: View {
    @Environment(\.colorScheme) var colorScheme
    let title: String
    let subtitle: String
    let systemImage: String
    let accentColor: Color
    let badgeText: String
    let action: () -> Void
    
    var body: some View {
        Button(action: {
            HapticManager.shared.impact(style: .medium)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                action()
            }
        }) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(accentColor.opacity(colorScheme == .dark ? 0.22 : 0.14))
                        .frame(width: 40, height: 40)
                    
                    Image(systemName: systemImage)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(accentColor)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(title)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(.primary)
                        
                        Text(badgeText)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(accentColor)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(accentColor.opacity(0.12)))
                    }
                    
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.secondary.opacity(0.7))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .liquidGlass(cornerRadius: 16, accentColor: accentColor, elevation: 3)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Sleek Liquid Dose Row Card (Generous Padding, Authentic Apple Styling)
struct SleekLiquidDoseRowCard: View {
    @EnvironmentObject var store: DataStore
    @Environment(\.colorScheme) var colorScheme
    let dose: ScheduledDose
    var associatedMedicine: Medicine? = nil
    let onToggle: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // Medicine Form Icon with Soft Tinted Circle
            ZStack {
                Circle()
                    .fill(
                        dose.isTaken
                        ? AppTheme.neonGreen.opacity(0.15)
                        : (associatedMedicine?.colorHex != nil ? Color(hex: associatedMedicine!.colorHex).opacity(colorScheme == .dark ? 0.22 : 0.12) : AppTheme.primaryRed.opacity(0.12))
                    )
                    .frame(width: 42, height: 42)
                
                Image(systemName: associatedMedicine?.form.iconName ?? "pill.fill")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(
                        dose.isTaken
                        ? AppTheme.neonGreen
                        : (associatedMedicine?.colorHex != nil ? Color(hex: associatedMedicine!.colorHex) : AppTheme.primaryRed)
                    )
            }
            
            // Medicine Details & Timing
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(dose.medicineName)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(dose.isTaken ? .secondary : .primary)
                        .strikethrough(dose.isTaken, color: .secondary.opacity(0.5))
                    
                    if let med = associatedMedicine, (med.isLowStock || med.isExpiringSoon) {
                        Circle()
                            .fill(med.isLowStock ? AppTheme.alertOrange : AppTheme.primaryRed)
                            .frame(width: 6, height: 6)
                    }
                }
                
                HStack(spacing: 6) {
                    Text(dose.doseDescription)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.secondary)
                    
                    Text("•")
                        .foregroundColor(.secondary.opacity(0.5))
                    
                    HStack(spacing: 3) {
                        Image(systemName: "clock")
                            .font(.system(size: 10))
                        Text(dose.timeString)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(dose.isTaken ? .secondary : AppTheme.primaryRed)
                    
                    if dose.assignedMemberName != "Ayush" {
                        Text("(\(dose.assignedMemberName))")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundColor(AppTheme.quantumPurple)
                    }
                }
            }
            
            Spacer()
            
            // Checkmark Toggle Button
            Button(action: {
                HapticManager.shared.notification(type: .success)
                withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) {
                    onToggle()
                }
            }) {
                ZStack {
                    Circle()
                        .stroke(
                            dose.isTaken ? AppTheme.neonGreen : Color.secondary.opacity(0.35),
                            lineWidth: 2
                        )
                        .frame(width: 32, height: 32)
                    
                    if dose.isTaken {
                        Circle()
                            .fill(AppTheme.neonGreen)
                            .frame(width: 32, height: 32)
                            .shadow(color: AppTheme.neonGreen.opacity(0.4), radius: 5, x: 0, y: 0)
                        
                        Image(systemName: "checkmark")
                            .font(.system(size: 14, weight: .heavy))
                            .foregroundColor(.white)
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .liquidGlass(cornerRadius: 16, accentColor: dose.isTaken ? AppTheme.neonGreen : Color.clear, elevation: 3)
        .contextMenu {
            if let med = associatedMedicine {
                Button(action: {
                    store.refillMedicine(medicineId: med.id, amount: 30)
                }) {
                    Label("Refill Stock (+30 pills)", systemImage: "plus.circle.fill")
                }
            }
            
            Button(role: .destructive, action: {
                store.deleteMedicine(id: dose.medicineId)
            }) {
                Label("Delete Medicine", systemImage: "trash.fill")
            }
        }
    }
}

// MARK: - Filter Status Button Component
struct FilterStatusButton: View {
    @Environment(\.colorScheme) var colorScheme
    let title: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: {
            HapticManager.shared.impact(style: .light)
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                action()
            }
        }) {
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundColor(isSelected ? .white : .secondary)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(isSelected ? AppTheme.primaryRed : (colorScheme == .dark ? Color(red: 24/255, green: 32/255, blue: 50/255) : Color.white))
                )
                .overlay(
                    Capsule()
                        .stroke(isSelected ? Color.clear : Color.secondary.opacity(0.18), lineWidth: 1)
                )
                .shadow(color: isSelected ? AppTheme.primaryRed.opacity(0.3) : Color.clear, radius: 3, x: 0, y: 1)
        }
    }
}

// MARK: - Animated Live Heartbeat ECG Banner Component (Realistic Lub-Dub & Hospital-Grade Telemetry)
struct HomeLiveHeartbeatCard: View {
    @EnvironmentObject var store: DataStore
    @Environment(\.colorScheme) var colorScheme
    
    @State private var heartBeatScale: CGFloat = 1.0
    @State private var rippleScale: CGFloat = 1.0
    @State private var rippleOpacity: Double = 0.55
    @State private var showSyncedHapticTag: Bool = false
    @State private var cardiacTimer: Timer? = nil
    
    var currentBPM: Double {
        let val = store.latestVital(for: .heartRate)?.value ?? 72.0
        return val > 30 ? val : 72.0
    }
    
    var body: some View {
        Button(action: {
            triggerTactilePulse()
            withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                store.selectedTab = 6
            }
        }) {
            HStack(spacing: 9) {
                // 1. Dual-Phase Beating Heart & Halo
                ZStack {
                    // Outward expanding cardiac shockwave
                    Circle()
                        .stroke(AppTheme.primaryRed.opacity(rippleOpacity), lineWidth: 1.5)
                        .frame(width: 32, height: 32)
                        .scaleEffect(rippleScale)
                    
                    // Radial glow backdrop
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    AppTheme.primaryRed.opacity(0.35),
                                    AppTheme.primaryRed.opacity(0.08),
                                    Color.clear
                                ],
                                center: .center,
                                startRadius: 2,
                                endRadius: 18
                            )
                        )
                        .frame(width: 34, height: 34)
                        .scaleEffect(heartBeatScale)
                    
                    // 3D Beating Heart Icon
                    Image(systemName: "heart.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(AppTheme.primaryRed)
                        .scaleEffect(heartBeatScale)
                        .shadow(color: AppTheme.primaryRed.opacity(0.6), radius: heartBeatScale > 1.1 ? 6 : 2)
                }
                .frame(width: 34, height: 34)
                .onTapGesture {
                    triggerTactilePulse()
                }
                
                // 2. Metrics & Telemetry Readout
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 3) {
                        Text("\(Int(currentBPM))")
                            .font(.system(size: 15, weight: .heavy, design: .rounded))
                            .foregroundColor(.primary)
                        
                        Text("BPM")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(AppTheme.primaryRed)
                    }
                    
                    HStack(spacing: 3) {
                        Circle()
                            .fill(AppTheme.neonGreen)
                            .frame(width: 5, height: 5)
                            .opacity(heartBeatScale > 1.05 ? 1.0 : 0.6)
                        
                        Text(showSyncedHapticTag ? "Pulse Synced" : "Sinus Rhythm")
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .foregroundColor(showSyncedHapticTag ? AppTheme.primaryRed : .secondary)
                            .animation(.easeInOut(duration: 0.2), value: showSyncedHapticTag)
                    }
                }
                
                // 3. Clinical Telemetry ECG Waveform Viewport
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(colorScheme == .dark ? Color.black.opacity(0.35) : Color(red: 240/255, green: 243/255, blue: 250/255))
                    
                    ECGHeartbeatView(
                        strokeColor: AppTheme.primaryRed,
                        lineWidth: 1.8,
                        height: 24,
                        bpm: currentBPM,
                        showGrid: true,
                        showGlowHead: true
                    )
                    .padding(.horizontal, 4)
                }
                .frame(height: 28)
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(AppTheme.primaryRed.opacity(0.18), lineWidth: 0.8)
                )
                
                // 4. Quick Optical Scan Button
                Button(action: {
                    HapticManager.shared.impact(style: .medium)
                    store.showingPulseScanner = true
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: "sensor.tag.radiowaves.forward.fill")
                            .font(.system(size: 9, weight: .bold))
                        Text("Scan")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(AppTheme.primaryRed)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(AppTheme.primaryRed.opacity(0.12))
                    )
                    .overlay(
                        Capsule()
                            .stroke(AppTheme.primaryRed.opacity(0.25), lineWidth: 0.8)
                    )
                }
                .buttonStyle(PlainButtonStyle())
                
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.secondary.opacity(0.8))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .liquidGlass(cornerRadius: 14, accentColor: AppTheme.primaryRed.opacity(0.4), elevation: 3)
        }
        .buttonStyle(PlainButtonStyle())
        .padding(.horizontal, 16)
        .onAppear {
            startCardiacCycle()
        }
        .onDisappear {
            cardiacTimer?.invalidate()
            cardiacTimer = nil
        }
    }
    
    private func triggerTactilePulse() {
        HapticManager.shared.impact(style: .rigid)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            HapticManager.shared.impact(style: .light)
        }
        withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) {
            showSyncedHapticTag = true
            heartBeatScale = 1.28
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            withAnimation(.easeOut(duration: 0.3)) {
                showSyncedHapticTag = false
                heartBeatScale = 1.0
            }
        }
    }
    
    private func startCardiacCycle() {
        cardiacTimer?.invalidate()
        let beatInterval = max(60.0 / currentBPM, 0.75)
        
        cardiacTimer = Timer.scheduledTimer(withTimeInterval: beatInterval, repeats: true) { _ in
            withAnimation(.spring(response: 0.16, dampingFraction: 0.55)) {
                heartBeatScale = 1.18
                rippleScale = 1.45
                rippleOpacity = 0.0
            }
            
            // Clean single relaxation phase (Eliminates excessive runloop wakes)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) {
                withAnimation(.easeOut(duration: 0.25)) {
                    heartBeatScale = 1.0
                    rippleScale = 1.0
                    rippleOpacity = 0.55
                }
            }
        }
    }
}

typealias FuturisticDoseRowCard = SleekLiquidDoseRowCard

// MARK: - Upcoming Medicine Container Fast Diagonal Light Sweep Animation (Top-Left to Bottom-Right)
struct UpcomingContainerDiagonalSweepAnimation: View {
    @State private var isAnimating: Bool = false
    
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let diagonal = sqrt(w * w + h * h)
            
            ZStack {
                // Fast diagonal radiant light beam traveling briskly from top-left to bottom-right
                Rectangle()
                    .fill(
                        LinearGradient(
                            stops: [
                                .init(color: Color.clear, location: 0.0),
                                .init(color: Color.white.opacity(0.12), location: 0.25),
                                .init(color: Color.white.opacity(0.65), location: 0.50),
                                .init(color: Color.white.opacity(0.12), location: 0.75),
                                .init(color: Color.clear, location: 1.0)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: diagonal * 0.95, height: diagonal * 1.8)
                    .rotationEffect(.degrees(25))
                    .offset(
                        x: isAnimating ? w * 1.4 : -w * 1.4,
                        y: isAnimating ? h * 1.4 : -h * 1.4
                    )
                
                // Leading-edge glowing specular flare traveling rapidly diagonally
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.white.opacity(0.92), Color.white.opacity(0.35), Color.clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: 45
                        )
                    )
                    .frame(width: 90, height: 90)
                    .offset(
                        x: isAnimating ? (w / 2 + 80) : (-w / 2 - 80),
                        y: isAnimating ? (h / 2 + 55) : (-h / 2 - 55)
                    )
            }
            .onAppear {
                withAnimation(
                    .easeInOut(duration: 1.15)
                    .repeatForever(autoreverses: false)
                ) {
                    isAnimating = true
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .allowsHitTesting(false)
    }
}
