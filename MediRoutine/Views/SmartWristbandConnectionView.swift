import SwiftUI

struct SmartWristbandConnectionView: View {
    @EnvironmentObject var store: DataStore
    @Environment(\.presentationMode) var presentationMode
    @Environment(\.colorScheme) var colorScheme
    @State private var isPulsingRadar: Bool = false
    @State private var showingDisconnectConfirm: Bool = false
    
    var body: some View {
        NavigationView {
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 18) {
                    // MARK: - 1. Hero 3D Wristband Device Visualizer
                    heroWearableVisualizer
                    
                    // MARK: - 2. Live Telemetry Stream Grid
                    liveTelemetryGrid
                    
                    // MARK: - 3. Smart Medicine & Safety Automations
                    smartWearableAutomations
                    
                    // MARK: - 4. Available & Nearby Wearable Devices
                    nearbyDevicesSection
                    
                    Spacer()
                        .frame(height: 30)
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
            }
            .background(
                Group {
                    if colorScheme == .dark {
                        Color(red: 10/255, green: 14/255, blue: 26/255)
                    } else {
                        Color(red: 246/255, green: 248/255, blue: 252/255)
                    }
                }
                .ignoresSafeArea()
            )
            .navigationTitle("Apple Watch & Wearables")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        HapticManager.shared.impact(style: .light)
                        presentationMode.wrappedValue.dismiss()
                    }
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundColor(AppTheme.primaryRed)
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        store.syncWristbandTelemetryNow()
                    }) {
                        HStack(spacing: 4) {
                            if store.isWristbandSyncing {
                                ProgressView()
                                    .scaleEffect(0.8)
                            } else {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 14, weight: .bold))
                            }
                            Text(store.isWristbandSyncing ? "Syncing..." : "Sync")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(AppTheme.cyberCyan)
                    }
                    .disabled(store.isWristbandSyncing || !store.connectedWristband.isConnected)
                }
            }
            .alert("Disconnect \(store.connectedWristband.name)?", isPresented: $showingDisconnectConfirm) {
                Button("Cancel", role: .cancel) { }
                Button("Disconnect", role: .destructive) {
                    store.disconnectWristband()
                }
            } message: {
                Text("Real-time vitals, autonomous fall detection, and Apple Watch Taptic Engine dose alarms will be paused until re-connected.")
            }
        }
    }
    
    // MARK: - Hero Wearable Visualizer
    private var heroWearableVisualizer: some View {
        VStack(spacing: 16) {
            ZStack {
                // Pulsing Bluetooth Signal Radar Waves
                if store.connectedWristband.isConnected {
                    ForEach(1...3, id: \.self) { ring in
                        Circle()
                            .stroke(
                                Color(red: 45/255, green: 212/255, blue: 255/255).opacity(0.35 / Double(ring)),
                                lineWidth: 1.5
                            )
                            .frame(width: 90 + CGFloat(ring * 32), height: 90 + CGFloat(ring * 32))
                            .scaleEffect(isPulsingRadar ? 1.08 : 0.94)
                            .animation(
                                .easeInOut(duration: 1.8)
                                .repeatForever(autoreverses: true)
                                .delay(Double(ring) * 0.25),
                                value: isPulsingRadar
                            )
                    }
                }
                
                // 3D Wristband Glow Shadow
                Circle()
                    .fill(Color(red: 14/255, green: 125/255, blue: 248/255).opacity(0.35))
                    .frame(width: 96, height: 96)
                    .blur(radius: 12)
                
                // 3D Metallic Optical Base
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 45/255, green: 212/255, blue: 255/255),
                                Color(red: 14/255, green: 110/255, blue: 240/255),
                                Color(red: 3/255, green: 35/255, blue: 125/255)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 96, height: 96)
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.85), lineWidth: 2)
                    )
                    .shadow(color: Color.black.opacity(0.25), radius: 8, x: 0, y: 5)
                
                // Wristband / Watch Icon
                Image(systemName: "applewatch.radiowaves.left.and.right")
                    .font(.system(size: 46, weight: .bold))
                    .foregroundColor(.white)
                    .shadow(color: Color.black.opacity(0.3), radius: 3, x: 0, y: 2)
            }
            .frame(height: 150)
            .padding(.top, 10)
            
            // Device Title & Connection Telemetry Pills
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Text(store.connectedWristband.name)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.primary)
                    
                    if store.connectedWristband.isAppleWatch {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(AppTheme.cyberCyan)
                    }
                }
                
                Text("\(store.connectedWristband.brand) • \(store.connectedWristband.model)")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(.secondary)
                
                HStack(spacing: 8) {
                    // Status Pill
                    HStack(spacing: 5) {
                        Circle()
                            .fill(store.connectedWristband.isConnected ? AppTheme.neonGreen : Color.red)
                            .frame(width: 7, height: 7)
                        Text(store.connectedWristband.isConnected ? (store.connectedWristband.isAppleWatch ? "watchOS Paired" : "BLE 5.3 Connected") : "Disconnected")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(store.connectedWristband.isConnected ? AppTheme.neonGreen : Color.red)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill((store.connectedWristband.isConnected ? AppTheme.neonGreen : Color.red).opacity(0.12)))
                    
                    // Battery Pill
                    HStack(spacing: 4) {
                        Image(systemName: store.connectedWristband.batteryLevel > 20 ? "battery.100.bolt" : "battery.25")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(store.connectedWristband.batteryLevel > 20 ? Color.green : Color.orange)
                        Text("\(store.connectedWristband.batteryLevel)%")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(.primary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.secondary.opacity(0.12)))
                    
                    // RSSI / WatchConnectivity Pill
                    HStack(spacing: 4) {
                        Image(systemName: store.connectedWristband.isAppleWatch ? "applewatch.side.right" : "antenna.radiowaves.left.and.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(AppTheme.cyberCyan)
                        Text(store.connectedWristband.isAppleWatch ? "WatchKit BLE" : "\(store.connectedWristband.rssi) dBm")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.secondary.opacity(0.12)))
                }
            }
            
            // Sync / Connect & Disconnect Action Buttons
            HStack(spacing: 12) {
                if store.connectedWristband.isConnected {
                    Button(action: {
                        store.syncWristbandTelemetryNow()
                    }) {
                        HStack(spacing: 8) {
                            if store.isWristbandSyncing {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 14, weight: .bold))
                            }
                            Text(store.isWristbandSyncing ? "Syncing Telemetry..." : "1-Tap Sync Telemetry")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(
                            LinearGradient(
                                colors: [
                                    Color(red: 14/255, green: 125/255, blue: 248/255),
                                    Color(red: 2/255, green: 65/255, blue: 205/255)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .shadow(color: Color(red: 14/255, green: 125/255, blue: 248/255).opacity(0.35), radius: 6, x: 0, y: 3)
                    }
                    .disabled(store.isWristbandSyncing)
                    
                    Button(action: {
                        showingDisconnectConfirm = true
                    }) {
                        Text("Disconnect")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundColor(Color.red)
                            .padding(.horizontal, 14)
                            .frame(height: 44)
                            .background(Color.red.opacity(0.10))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                } else {
                    Button(action: {
                        store.connectDefaultWristband()
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: store.connectedWristband.isAppleWatch ? "applewatch.radiowaves.left.and.right" : "antenna.radiowaves.left.and.right")
                                .font(.system(size: 15, weight: .bold))
                            Text(store.connectedWristband.isAppleWatch ? "Connect Apple Watch (watchOS 11)" : "Connect Wristband (BLE 5.3)")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(
                            LinearGradient(
                                colors: [
                                    Color(red: 14/255, green: 125/255, blue: 248/255),
                                    Color(red: 2/255, green: 65/255, blue: 205/255)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .shadow(color: Color(red: 14/255, green: 125/255, blue: 248/255).opacity(0.35), radius: 6, x: 0, y: 3)
                    }
                }
            }
            .padding(.horizontal, 12)
        }
        .padding(16)
        .liquidGlass(cornerRadius: 22, accentColor: AppTheme.cyberCyan.opacity(0.4), elevation: 4)
        .onAppear {
            isPulsingRadar = true
        }
    }
    
    // MARK: - Live Telemetry Grid
    private var liveTelemetryGrid: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(store.connectedWristband.isAppleWatch ? "Apple Watch Live Telemetry" : "Live Wearable Telemetry")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.primary)
                Spacer()
                Text(store.connectedWristband.isAppleWatch ? "HealthKit & Optical HR" : "Optical PPG Active")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(AppTheme.neonGreen)
            }
            
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                // Heart Rate
                TelemetrySensorTile(
                    title: "Heart Rate",
                    valueText: "\(Int(store.connectedWristband.liveHeartRate))",
                    unit: "BPM",
                    status: "Resting Normal",
                    iconName: "heart.fill",
                    accentColor: AppTheme.primaryRed
                )
                
                // SpO2
                TelemetrySensorTile(
                    title: "Blood Oxygen",
                    valueText: String(format: "%.1f", store.connectedWristband.liveSpO2),
                    unit: "%",
                    status: "Optimal 98%+",
                    iconName: "lungs.fill",
                    accentColor: AppTheme.cyberCyan
                )
                
                // Skin Temperature
                TelemetrySensorTile(
                    title: "Skin Temp",
                    valueText: String(format: "%.1f", store.connectedWristband.liveTemperature),
                    unit: "°C",
                    status: "Normal Baseline",
                    iconName: "thermometer.medium",
                    accentColor: Color.orange
                )
                
                // Daily Steps
                TelemetrySensorTile(
                    title: "Pedometer",
                    valueText: "\(store.connectedWristband.dailySteps)",
                    unit: "Steps",
                    status: "\(store.connectedWristband.activeCalories) kcal burn",
                    iconName: "figure.walk",
                    accentColor: AppTheme.neonGreen
                )
            }
        }
    }
    
    // MARK: - Smart Automations
    private var smartWearableAutomations: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(store.connectedWristband.isAppleWatch ? "Apple Watch Health Automations" : "Wearable Health Automations")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundColor(.primary)
            
            VStack(spacing: 12) {
                // Haptic Dose Alarms
                Toggle(isOn: $store.connectedWristband.isVibrateOnMedicineEnabled) {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(AppTheme.primaryRed.opacity(0.15))
                                .frame(width: 36, height: 36)
                            Image(systemName: "bell.badge.waveform.fill")
                                .foregroundColor(AppTheme.primaryRed)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.connectedWristband.isAppleWatch ? "Apple Watch Taptic Dose Alarms" : "Tactile Dose Buzz Alarms")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundColor(.primary)
                            Text(store.connectedWristband.isAppleWatch ? "Gentle Taptic Engine wrist impulses at scheduled medication times" : "Gentle wrist vibration at scheduled medication times")
                                .font(.system(size: 11, weight: .regular))
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .tint(AppTheme.primaryRed)
                
                Divider()
                
                // Autonomous Fall Detection
                Toggle(isOn: $store.connectedWristband.isFallDetectionEnabled) {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(Color.orange.opacity(0.15))
                                .frame(width: 36, height: 36)
                            Image(systemName: "figure.fall")
                                .foregroundColor(Color.orange)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.connectedWristband.isAppleWatch ? "watchOS Autonomous Fall Detection" : "Autonomous Fall Detection")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundColor(.primary)
                            Text(store.connectedWristband.isAppleWatch ? "watchOS impact trigger instantly broadcasts emergency SOS" : "High-G impact trigger alerts emergency SOS contacts")
                                .font(.system(size: 11, weight: .regular))
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .tint(Color.orange)
                
                Divider()
                
                // Continuous Telemetry Stream
                Toggle(isOn: $store.connectedWristband.isContinuousTelemetryEnabled) {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(AppTheme.quantumPurple.opacity(0.15))
                                .frame(width: 36, height: 36)
                            Image(systemName: "waveform.path.ecg")
                                .foregroundColor(AppTheme.quantumPurple)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.connectedWristband.isAppleWatch ? "Apple Watch Cardiac & ECG Shield" : "Continuous Cardiac Shield")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundColor(.primary)
                            Text(store.connectedWristband.isAppleWatch ? "Monitors resting rhythm & syncs to HealthKit & Vault" : "Monitors resting arrhythmia & syncs to Health Vault")
                                .font(.system(size: 11, weight: .regular))
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .tint(AppTheme.quantumPurple)
            }
            .padding(14)
            .liquidGlass(cornerRadius: 18, elevation: 3)
        }
    }
    
    // MARK: - Nearby Discovered Wearables
    private var nearbyDevicesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Other Wearables & Devices")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundColor(.primary)
            
            VStack(spacing: 10) {
                ForEach(store.availableWristbands) { device in
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(device.isAppleWatch ? AppTheme.cyberCyan.opacity(0.15) : Color.secondary.opacity(0.12))
                                .frame(width: 40, height: 40)
                            Image(systemName: device.isAppleWatch ? "applewatch" : "waveform.path.ecg")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(device.isAppleWatch ? AppTheme.cyberCyan : .secondary)
                        }
                        
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 4) {
                                Text(device.name)
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundColor(.primary)
                                
                                if device.isAppleWatch {
                                    Text("watchOS")
                                        .font(.system(size: 9, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(AppTheme.cyberCyan.opacity(0.15)))
                                        .foregroundColor(AppTheme.cyberCyan)
                                }
                            }
                            
                            Text("\(device.brand) • \(device.batteryLevel)% Battery")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                        
                        Button(action: {
                            store.connectWristband(device: device)
                        }) {
                            Text(device.isAppleWatch ? "Connect Watch" : "Connect")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 6)
                                .background(
                                    LinearGradient(
                                        colors: device.isAppleWatch ? [Color(red: 14/255, green: 125/255, blue: 248/255), Color(red: 2/255, green: 65/255, blue: 205/255)] : [AppTheme.primaryRed, AppTheme.quantumPurple],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .clipShape(Capsule())
                        }
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(colorScheme == .dark ? Color.white.opacity(0.04) : Color.black.opacity(0.02))
                    )
                }
            }
            .padding(14)
            .liquidGlass(cornerRadius: 18, elevation: 3)
        }
    }
}

// MARK: - Telemetry Sensor Tile Component
struct TelemetrySensorTile: View {
    let title: String
    let valueText: String
    let unit: String
    let status: String
    let iconName: String
    let accentColor: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                ZStack {
                    Circle()
                        .fill(accentColor.opacity(0.15))
                        .frame(width: 28, height: 28)
                    Image(systemName: iconName)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(accentColor)
                }
                Spacer()
                Text(status)
                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                    .foregroundColor(accentColor)
                    .lineLimit(1)
            }
            
            HStack(alignment: .lastTextBaseline, spacing: 3) {
                Text(valueText)
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundColor(.primary)
                Text(unit)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(.secondary)
            }
            
            Text(title)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(.secondary)
        }
        .padding(12)
        .liquidGlass(cornerRadius: 16, accentColor: accentColor.opacity(0.4), elevation: 3)
    }
}
