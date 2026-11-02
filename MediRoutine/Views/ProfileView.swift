import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var store: DataStore
    @Environment(\.colorScheme) var colorScheme
    
    @State private var profileSection: Int = 0 // 0: Health Telemetry, 1: Account & Care
    @State private var selectedVitalTab: String = "Vitals"
    @State private var showingAddVitalSheet: Bool = false
    @State private var selectedVitalTypeForChart: VitalType = .heartRate
    @State private var showingResetAlert = false
    
    let vitalTabs = ["Vitals", "Steps", "Sleep", "Weight"]
    
    // Dynamic history for the selected vital type
    var chartRecords: [VitalRecord] {
        let history = store.vitalsHistory(for: selectedVitalTypeForChart, limit: 7)
        if history.isEmpty {
            return [
                VitalRecord(type: selectedVitalTypeForChart, value: 72, date: Date()),
                VitalRecord(type: selectedVitalTypeForChart, value: 74, date: Date().addingTimeInterval(3600))
            ]
        }
        return history
    }
    
    var averageValueText: String {
        let values = chartRecords.map { $0.value }
        guard !values.isEmpty else { return "--" }
        let avg = values.reduce(0, +) / Double(values.count)
        if selectedVitalTypeForChart == .temperature {
            return String(format: "%.1f %@", avg, selectedVitalTypeForChart.unit)
        }
        return "\(Int(avg)) \(selectedVitalTypeForChart.unit)"
    }
    
    var body: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 18) {
                // MARK: - Header Profile Card
                VStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(LinearGradient(colors: [AppTheme.primaryRed, AppTheme.quantumPurple], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 68, height: 68)
                            .shadow(color: AppTheme.primaryRed.opacity(0.35), radius: 8, x: 0, y: 4)
                        
                        Image(systemName: "person.crop.circle.fill")
                            .font(.system(size: 52))
                            .foregroundColor(.white)
                    }
                    
                    VStack(spacing: 2) {
                        Text(store.userName)
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundColor(.primary)
                        
                        Text(store.userEmail)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundColor(.secondary)
                    }
                    
                    HStack(spacing: 8) {
                        Text("Blood: \(store.userBloodGroup)")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(AppTheme.primaryRed)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(AppTheme.primaryRed.opacity(0.12)))
                        
                        Text("Age 20 • General")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.secondary.opacity(0.12)))
                        
                        Button(action: {
                            HapticManager.shared.impact(style: .light)
                            store.showingWristbandSheet = true
                        }) {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(store.connectedWristband.isConnected ? AppTheme.neonGreen : Color.orange)
                                    .frame(width: 6, height: 6)
                                Text(store.connectedWristband.isConnected ? (store.connectedWristband.isAppleWatch ? "Apple Watch Synced" : "Wristband Synced") : (store.connectedWristband.isAppleWatch ? "Apple Watch Paired" : "Wristband Disconnected"))
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundColor(store.connectedWristband.isConnected ? AppTheme.neonGreen : Color.orange)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .fill((store.connectedWristband.isConnected ? AppTheme.neonGreen : Color.orange).opacity(0.12))
                            )
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
                .padding(.top, 12)
                
                // MARK: - Liquid Glass Segmented Switcher (Health Telemetry vs Account & Care)
                HStack(spacing: 6) {
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                            profileSection = 0
                        }
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "waveform.path.ecg")
                                .font(.system(size: 13, weight: .bold))
                            Text("Health Telemetry")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(profileSection == 0 ? AppTheme.primaryRed : Color.clear)
                        )
                        .foregroundColor(profileSection == 0 ? .white : .secondary)
                    }
                    
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                            profileSection = 1
                        }
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "gearshape.fill")
                                .font(.system(size: 13, weight: .bold))
                            Text("Account & Care")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(profileSection == 1 ? AppTheme.primaryRed : Color.clear)
                        )
                        .foregroundColor(profileSection == 1 ? .white : .secondary)
                    }
                }
                .padding(4)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(colorScheme == .dark ? Color(red: 24/255, green: 32/255, blue: 50/255).opacity(0.8) : Color.black.opacity(0.05))
                )
                .padding(.horizontal, 16)
                
                if profileSection == 0 {
                    // MARK: - HEALTH TRACKER & BIOMETRIC TELEMETRY
                    VStack(spacing: 16) {
                        // Quick Action Buttons (Log Vital & Pulse Scanner)
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text("Biometric Telemetry")
                                        .font(.system(size: 18, weight: .bold, design: .rounded))
                                    Circle().fill(AppTheme.neonGreen).frame(width: 7, height: 7)
                                }
                                Text("Real-time clinical vitals & sync")
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            HStack(spacing: 8) {
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    store.showingPulseScanner = true
                                }) {
                                    HStack(spacing: 4) {
                                        Image(systemName: "waveform.path.ecg")
                                        Text("Pulse")
                                    }
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundColor(AppTheme.primaryRed)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .liquidGlass(cornerRadius: 12, accentColor: AppTheme.primaryRed, elevation: 3)
                                }
                                
                                Button(action: {
                                    HapticManager.shared.impact(style: .medium)
                                    showingAddVitalSheet = true
                                }) {
                                    HStack(spacing: 4) {
                                        Image(systemName: "plus")
                                        Text("Log")
                                    }
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(Capsule().fill(AppTheme.heroRedGradient))
                                    .shadow(color: AppTheme.primaryRed.opacity(0.35), radius: 5, x: 0, y: 2)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        
                        // Category Pills: Vitals, Steps, Sleep, Weight
                        HStack(spacing: 8) {
                            ForEach(vitalTabs, id: \.self) { tab in
                                Button(action: {
                                    withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                                        selectedVitalTab = tab
                                    }
                                    HapticManager.shared.impact(style: .light)
                                }) {
                                    Text(tab)
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .fill(selectedVitalTab == tab ? AppTheme.primaryRed : (store.isDarkMode ? Color(red: 24/255, green: 32/255, blue: 50/255) : Color.white))
                                        )
                                        .foregroundColor(selectedVitalTab == tab ? .white : .secondary)
                                        .shadow(color: Color.black.opacity(selectedVitalTab == tab ? 0.15 : 0.02), radius: 4, x: 0, y: 2)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        
                        if selectedVitalTab == "Vitals" {
                            // 2x2 Grid of Vitals bound to DataStore
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                                let hr = store.latestVital(for: .heartRate)
                                DynamicVitalCard(
                                    type: .heartRate,
                                    valueText: hr?.displayValue ?? "72",
                                    unit: VitalType.heartRate.unit,
                                    status: hr?.status ?? "Normal",
                                    isSelected: selectedVitalTypeForChart == .heartRate
                                ) {
                                    withAnimation(.spring()) { selectedVitalTypeForChart = .heartRate }
                                }
                                
                                let bp = store.latestVital(for: .bloodPressure)
                                DynamicVitalCard(
                                    type: .bloodPressure,
                                    valueText: bp?.displayValue ?? "118/76",
                                    unit: VitalType.bloodPressure.unit,
                                    status: bp?.status ?? "Optimal",
                                    isSelected: selectedVitalTypeForChart == .bloodPressure
                                ) {
                                    withAnimation(.spring()) { selectedVitalTypeForChart = .bloodPressure }
                                }
                                
                                let bs = store.latestVital(for: .bloodSugar)
                                DynamicVitalCard(
                                    type: .bloodSugar,
                                    valueText: bs?.displayValue ?? "92",
                                    unit: VitalType.bloodSugar.unit,
                                    status: bs?.status ?? "Normal",
                                    isSelected: selectedVitalTypeForChart == .bloodSugar
                                ) {
                                    withAnimation(.spring()) { selectedVitalTypeForChart = .bloodSugar }
                                }
                                
                                let temp = store.latestVital(for: .temperature)
                                DynamicVitalCard(
                                    type: .temperature,
                                    valueText: temp?.displayValue ?? "36.6",
                                    unit: VitalType.temperature.unit,
                                    status: temp?.status ?? "Normal",
                                    isSelected: selectedVitalTypeForChart == .temperature
                                ) {
                                    withAnimation(.spring()) { selectedVitalTypeForChart = .temperature }
                                }
                            }
                            .padding(.horizontal, 16)
                            
                            // Dynamic Telemetry Trend Spline Chart
                            VStack(spacing: 14) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(selectedVitalTypeForChart.rawValue) Telemetry")
                                            .font(.system(size: 16, weight: .bold, design: .rounded))
                                            .foregroundColor(.primary)
                                        
                                        Text("Average: \(averageValueText)")
                                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                            .foregroundColor(selectedVitalTypeForChart.color)
                                    }
                                    
                                    Spacer()
                                    
                                    Text("7-Day Trend")
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .foregroundColor(.secondary)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Capsule().fill(Color.secondary.opacity(0.12)))
                                }
                                
                                DynamicSplineChart(records: chartRecords, vitalType: selectedVitalTypeForChart)
                                    .frame(height: 130)
                            }
                            .padding(16)
                            .liquidGlass(cornerRadius: 20, accentColor: selectedVitalTypeForChart.color.opacity(0.5), elevation: 4)
                            .padding(.horizontal, 16)
                        } else if selectedVitalTab == "Steps" {
                            // Steps Card
                            VStack(alignment: .leading, spacing: 14) {
                                HStack {
                                    Text("Daily Step Telemetry")
                                        .font(.system(size: 16, weight: .bold, design: .rounded))
                                    Spacer()
                                    Text("Goal: 10,000")
                                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .foregroundColor(.secondary)
                                }
                                
                                HStack(spacing: 20) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        let stepsVal = store.latestVital(for: .steps)?.value ?? 8240
                                        Text("\(Int(stepsVal))")
                                            .font(.system(size: 32, weight: .heavy, design: .rounded))
                                            .foregroundColor(Color.orange)
                                        Text("Steps walked today")
                                            .font(.system(size: 12, weight: .medium, design: .rounded))
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 4) {
                                        Text("6.2 km")
                                            .font(.system(size: 18, weight: .bold, design: .rounded))
                                        Text("380 kcal burned")
                                            .font(.system(size: 12, weight: .medium, design: .rounded))
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                            .padding(18)
                            .liquidGlass(cornerRadius: 20, accentColor: Color.orange, elevation: 4)
                            .padding(.horizontal, 16)
                        } else if selectedVitalTab == "Sleep" {
                            // Sleep Card
                            VStack(alignment: .leading, spacing: 14) {
                                HStack {
                                    Text("Rest & Sleep Quality")
                                        .font(.system(size: 16, weight: .bold, design: .rounded))
                                    Spacer()
                                    Text("Restful")
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                        .foregroundColor(AppTheme.quantumPurple)
                                }
                                
                                HStack(spacing: 20) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        let sleepVal = store.latestVital(for: .sleep)?.value ?? 7.8
                                        Text(String(format: "%.1f hrs", sleepVal))
                                            .font(.system(size: 32, weight: .heavy, design: .rounded))
                                            .foregroundColor(AppTheme.quantumPurple)
                                        Text("Deep sleep: 2h 15m")
                                            .font(.system(size: 12, weight: .medium, design: .rounded))
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 4) {
                                        Text("92% Score")
                                            .font(.system(size: 18, weight: .bold, design: .rounded))
                                            .foregroundColor(AppTheme.neonGreen)
                                        Text("Optimal recovery")
                                            .font(.system(size: 12, weight: .medium, design: .rounded))
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                            .padding(18)
                            .liquidGlass(cornerRadius: 20, accentColor: AppTheme.quantumPurple, elevation: 4)
                            .padding(.horizontal, 16)
                        } else if selectedVitalTab == "Weight" {
                            // Weight & BMI Card
                            VStack(alignment: .leading, spacing: 14) {
                                HStack {
                                    Text("Body Mass & Weight")
                                        .font(.system(size: 16, weight: .bold, design: .rounded))
                                    Spacer()
                                    Text("BMI 21.8 (Healthy)")
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                        .foregroundColor(AppTheme.cyberCyan)
                                }
                                
                                HStack(spacing: 20) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        let weightVal = store.latestVital(for: .weight)?.value ?? 68.0
                                        Text(String(format: "%.1f kg", weightVal))
                                            .font(.system(size: 32, weight: .heavy, design: .rounded))
                                            .foregroundColor(AppTheme.cyberCyan)
                                        Text("Target: 66.0 kg")
                                            .font(.system(size: 12, weight: .medium, design: .rounded))
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 4) {
                                        Text("-1.2 kg")
                                            .font(.system(size: 18, weight: .bold, design: .rounded))
                                            .foregroundColor(AppTheme.neonGreen)
                                        Text("Past 30 days")
                                            .font(.system(size: 12, weight: .medium, design: .rounded))
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                            .padding(18)
                            .liquidGlass(cornerRadius: 20, accentColor: AppTheme.cyberCyan, elevation: 4)
                            .padding(.horizontal, 16)
                        }
                    }
                } else {
                    // MARK: - ACCOUNT & CONNECTED CARE HUB
                    VStack(spacing: 14) {
                        // Connected Services & Care Hub
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Connected Services & Care")
                                .font(.subheadline)
                                .fontWeight(.bold)
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 4)
                            
                            VStack(spacing: 12) {
                                // Family Circle Navigation Link
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                                        store.selectedTab = 5
                                    }
                                }) {
                                    HStack {
                                        ZStack {
                                            Circle().fill(AppTheme.quantumPurple.opacity(0.15)).frame(width: 36, height: 36)
                                            Image(systemName: "person.2.fill").foregroundColor(AppTheme.quantumPurple)
                                        }
                                        
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("Family Circle & Sync")
                                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                                .foregroundColor(.primary)
                                            Text("\(store.familyMembers.count) family members connected")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                        
                                        Spacer()
                                        
                                        Image(systemName: "chevron.right")
                                            .foregroundColor(.secondary)
                                    }
                                }
                                
                                Divider()
                                
                                // Medical History Vault Link
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                                        store.selectedTab = 3
                                    }
                                }) {
                                    HStack {
                                        ZStack {
                                            Circle().fill(AppTheme.infoBlue.opacity(0.15)).frame(width: 36, height: 36)
                                            Image(systemName: "folder.fill").foregroundColor(AppTheme.infoBlue)
                                        }
                                        
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("Medical History Vault")
                                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                                .foregroundColor(.primary)
                                            Text("\(store.medicalDocuments.count) encrypted medical documents")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                        
                                        Spacer()
                                        
                                        Image(systemName: "chevron.right")
                                            .foregroundColor(.secondary)
                                    }
                                }
                                
                                Divider()
                                
                                // Doctor Consultations Link
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                                        store.selectedTab = 2
                                    }
                                }) {
                                    HStack {
                                        ZStack {
                                            Circle().fill(AppTheme.primaryRed.opacity(0.15)).frame(width: 36, height: 36)
                                            Image(systemName: "stethoscope").foregroundColor(AppTheme.primaryRed)
                                        }
                                        
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("Doctor Consultations")
                                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                                .foregroundColor(.primary)
                                            Text("\(store.doctors.count) doctors, \(store.appointments.count) active bookings")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                        
                                        Spacer()
                                        
                                        Image(systemName: "chevron.right")
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                            .padding(16)
                            .modernCard(cornerRadius: 18)
                        }
                        .padding(.horizontal, 16)
                        
                        // Preferences Section
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Preferences")
                                .font(.subheadline)
                                .fontWeight(.bold)
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 4)
                            
                            VStack(spacing: 12) {
                                // Dark Mode Toggle
                                HStack {
                                    ZStack {
                                        Circle().fill(Color.purple.opacity(0.15)).frame(width: 36, height: 36)
                                        Image(systemName: "moon.fill").foregroundColor(.purple)
                                    }
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Dark Mode")
                                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                                        Text("OLED high-contrast interface")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    
                                    Spacer()
                                    
                                    Toggle("", isOn: $store.isDarkMode)
                                        .labelsHidden()
                                }
                                
                                Divider()
                                
                                // Language Picker
                                HStack {
                                    ZStack {
                                        Circle().fill(Color.blue.opacity(0.15)).frame(width: 36, height: 36)
                                        Image(systemName: "globe").foregroundColor(.blue)
                                    }
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Language / भाषा")
                                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                                        Text("English + Regional Languages")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    
                                    Spacer()
                                    
                                    Picker("", selection: $store.currentLanguage) {
                                        ForEach(AppLanguage.allCases, id: \.self) { lang in
                                            Text(lang.rawValue).tag(lang)
                                        }
                                    }
                                    .pickerStyle(MenuPickerStyle())
                                }
                            }
                            .padding(16)
                            .modernCard(cornerRadius: 18)
                        }
                        .padding(.horizontal, 16)
                        
                        // Safety & Support
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Safety & Support")
                                .font(.subheadline)
                                .fontWeight(.bold)
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 4)
                            
                            VStack(spacing: 12) {
                                Button(action: {
                                    store.showingSOSSheet = true
                                }) {
                                    HStack {
                                        ZStack {
                                            Circle().fill(Color.red.opacity(0.15)).frame(width: 36, height: 36)
                                            Image(systemName: "cross.fill").foregroundColor(.red)
                                        }
                                        
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("Emergency Help & SOS")
                                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                                .foregroundColor(.primary)
                                            Text("112 / 108 direct dispatch")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                        
                                        Spacer()
                                        
                                        Image(systemName: "chevron.right")
                                            .foregroundColor(.secondary)
                                    }
                                }
                                
                                Divider()
                                
                                HStack {
                                    ZStack {
                                        Circle().fill(Color.green.opacity(0.15)).frame(width: 36, height: 36)
                                        Image(systemName: "shield.checkmark.fill").foregroundColor(.green)
                                    }
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Privacy & Medical Data")
                                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                                        Text("Protected on-device with Secure Enclave")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    
                                    Spacer()
                                }
                                
                                Divider()
                                
                                // MARK: - Smart Wristband Connection (Last Option in Safety & Hardware)
                                Button(action: {
                                    HapticManager.shared.impact(style: .medium)
                                    store.showingWristbandSheet = true
                                }) {
                                    HStack {
                                        ZStack {
                                            Circle()
                                                .fill(
                                                    LinearGradient(
                                                        colors: [Color(red: 45/255, green: 212/255, blue: 255/255), Color(red: 14/255, green: 110/255, blue: 240/255)],
                                                        startPoint: .topLeading,
                                                        endPoint: .bottomTrailing
                                                    )
                                                    .opacity(0.18)
                                                )
                                                .frame(width: 36, height: 36)
                                            Image(systemName: "applewatch.radiowaves.left.and.right")
                                                .foregroundColor(Color(red: 14/255, green: 110/255, blue: 240/255))
                                        }
                                        
                                        VStack(alignment: .leading, spacing: 2) {
                                            HStack(spacing: 6) {
                                                Text("Apple Watch & Wearable Sync")
                                                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                                                    .foregroundColor(.primary)
                                                
                                                Circle()
                                                    .fill(store.connectedWristband.isConnected ? AppTheme.neonGreen : Color.secondary)
                                                    .frame(width: 6, height: 6)
                                            }
                                            
                                            Text(store.connectedWristband.isConnected ? "\(store.connectedWristband.name) • \(store.connectedWristband.batteryLevel)% Battery" : "Pair Apple Watch Series 10, Ultra, or Bands")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                        
                                        Spacer()
                                        
                                        Image(systemName: "chevron.right")
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                            .padding(16)
                            .modernCard(cornerRadius: 18)
                        }
                        .padding(.horizontal, 16)
                        
                        // MARK: - Dedicated Wearable & Smart Wristband Card (Last Option in Profile Hub)
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Apple Watch & Smart Wearables")
                                .font(.subheadline)
                                .fontWeight(.bold)
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 4)
                            
                            Button(action: {
                                HapticManager.shared.impact(style: .medium)
                                store.showingWristbandSheet = true
                            }) {
                                HStack(spacing: 12) {
                                    ZStack {
                                        Circle()
                                            .fill(
                                                LinearGradient(
                                                    colors: [
                                                        Color(red: 45/255, green: 212/255, blue: 255/255),
                                                        Color(red: 14/255, green: 125/255, blue: 248/255),
                                                        Color(red: 2/255, green: 40/255, blue: 140/255)
                                                    ],
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                )
                                            )
                                            .frame(width: 46, height: 46)
                                            .overlay(
                                                Circle()
                                                    .stroke(Color.white.opacity(0.85), lineWidth: 1.5)
                                            )
                                            .shadow(color: Color(red: 14/255, green: 125/255, blue: 248/255).opacity(0.35), radius: 6, x: 0, y: 3)
                                        
                                        Image(systemName: "applewatch.radiowaves.left.and.right")
                                            .font(.system(size: 22, weight: .bold))
                                            .foregroundColor(.white)
                                    }
                                    
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Text(store.connectedWristband.isAppleWatch ? "Apple Watch Telemetry" : "Wristband Telemetry")
                                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                                .foregroundColor(.primary)
                                            
                                            HStack(spacing: 4) {
                                                Circle()
                                                    .fill(store.connectedWristband.isConnected ? AppTheme.neonGreen : Color.secondary)
                                                    .frame(width: 6, height: 6)
                                                Text(store.connectedWristband.isConnected ? "Active" : "Pair")
                                                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                                                    .foregroundColor(store.connectedWristband.isConnected ? AppTheme.neonGreen : Color.secondary)
                                            }
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill((store.connectedWristband.isConnected ? AppTheme.neonGreen : Color.secondary).opacity(0.12)))
                                        }
                                        
                                        Text("\(store.connectedWristband.name) • Live HR \(Int(store.connectedWristband.liveHeartRate)) BPM & \(store.connectedWristband.dailySteps) Steps")
                                            .font(.system(size: 12, weight: .medium, design: .rounded))
                                            .foregroundColor(.secondary)
                                    }
                                    
                                    Spacer()
                                    
                                    HStack(spacing: 4) {
                                        Image(systemName: "battery.100.bolt")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundColor(.green)
                                        Text("\(store.connectedWristband.batteryLevel)%")
                                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                                            .foregroundColor(.secondary)
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .padding(14)
                                .liquidGlass(cornerRadius: 18, accentColor: AppTheme.cyberCyan.opacity(0.35), elevation: 3)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        .padding(.horizontal, 16)
                        
                        // Reset Demo Data
                        VStack(spacing: 10) {
                            Button(action: {
                                showingResetAlert = true
                            }) {
                                Text("Reset to Default Demo Data")
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundColor(AppTheme.primaryRed)
                            }
                            
                            Text("MediRoutine v2.0 • Healthy Today, Happier Tomorrow")
                                .font(.system(size: 11, weight: .regular))
                                .foregroundColor(.secondary)
                        }
                        .padding(.top, 10)
                    }
                }
                
                Spacer()
                    .frame(height: 120)
            }
        }
        .navigationTitle("Profile & Health")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingAddVitalSheet) {
            AddVitalSheetView()
                .environmentObject(store)
        }
        .sheet(isPresented: $store.showingWristbandSheet) {
            SmartWristbandConnectionView()
                .environmentObject(store)
        }
        .alert("Reset Data?", isPresented: $showingResetAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Reset", role: .destructive) {
                store.loadMockData()
                HapticManager.shared.notification(type: .success)
            }
        } message: {
            Text("This will restore the original demo schedule, family members, and vitals from the design mockup.")
        }
    }
}
