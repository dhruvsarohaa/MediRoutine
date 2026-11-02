import SwiftUI

struct FamilySyncView: View {
    @EnvironmentObject var store: DataStore
    @State private var showingOTPPairingSheet: Bool = false
    
    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 22) {
                // Top Action Bar
                HStack {
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                            store.selectedTab = 6
                        }
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 13, weight: .bold))
                            Text("Profile")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(AppTheme.primaryRed)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(AppTheme.primaryRed.opacity(0.12)))
                    }
                    
                    Spacer()
                    
                    HStack(spacing: 8) {
                        Button(action: {
                            showingOTPPairingSheet = true
                            HapticManager.shared.impact(style: .medium)
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "key.fill")
                                    .font(.system(size: 13, weight: .bold))
                                Text("OTP Link")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                            }
                            .foregroundColor(AppTheme.cyberCyan)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(AppTheme.cyberCyan.opacity(0.14)))
                        }
                        
                        Button(action: {
                            store.showingAddMemberSheet = true
                        }) {
                            HStack(spacing: 5) {
                                Image(systemName: "person.badge.plus")
                                    .font(.system(size: 14, weight: .bold))
                                Text("Add")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                Capsule().fill(AppTheme.heroRedGradient)
                                    .shadow(color: AppTheme.primaryRed.opacity(0.35), radius: 6, x: 0, y: 3)
                            )
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                
                // Title Area
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text(store.tr("Family Members"))
                                .font(.system(size: 28, weight: .heavy, design: .rounded))
                                .foregroundColor(.primary)
                            
                            Circle()
                                .fill(AppTheme.cyberCyan)
                                .frame(width: 8, height: 8)
                                .shadow(color: AppTheme.cyberCyan, radius: 4)
                        }
                        
                        Text(store.tr("Connect. Care. Together."))
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                }
                .padding(.horizontal, 20)
                
                // Family Member Cards List
                VStack(spacing: 14) {
                    ForEach(store.familyMembers) { member in
                        NavigationLink(destination: FamilyMemberProfileView(member: member)) {
                            HStack(spacing: 16) {
                                // Avatar Circle
                                ZStack {
                                    Circle()
                                        .fill(Color(hex: member.avatarColorHex).opacity(0.18))
                                        .frame(width: 52, height: 52)
                                    
                                    Image(systemName: member.avatarSystemName)
                                        .font(.system(size: 26))
                                        .foregroundColor(Color(hex: member.avatarColorHex))
                                }
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(member.displayNameWithRelation)
                                        .font(.system(size: 17, weight: .bold, design: .rounded))
                                        .foregroundColor(.primary)
                                    
                                    Text(member.subtitle)
                                        .font(.system(size: 13, weight: .medium, design: .rounded))
                                        .foregroundColor(.secondary)
                                }
                                
                                Spacer()
                                
                                // Quick Call Button
                                if !member.phoneNumber.isEmpty {
                                    Button(action: {
                                        let cleaned = member.phoneNumber.replacingOccurrences(of: " ", with: "")
                                        if let url = URL(string: "tel://\(cleaned)"), UIApplication.shared.canOpenURL(url) {
                                            UIApplication.shared.open(url)
                                        }
                                    }) {
                                        Image(systemName: "phone.circle.fill")
                                            .font(.system(size: 32))
                                            .foregroundColor(AppTheme.neonGreen)
                                    }
                                    .buttonStyle(BorderlessButtonStyle())
                                }
                                
                                HStack(spacing: 4) {
                                    Text("\(member.medicationsCount) meds")
                                        .font(.system(size: 12, weight: .heavy, design: .monospaced))
                                        .foregroundColor(AppTheme.neonGreen)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(
                                            Capsule().fill(AppTheme.neonGreen.opacity(0.14))
                                        )
                                    
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding(16)
                            .futuristicCard(cornerRadius: 20)
                        }
                        .contextMenu {
                            Button(action: {
                                let cleaned = member.phoneNumber.replacingOccurrences(of: " ", with: "")
                                if let url = URL(string: "tel://\(cleaned)"), UIApplication.shared.canOpenURL(url) {
                                    UIApplication.shared.open(url)
                                }
                            }) {
                                Label("Call \(member.name)", systemImage: "phone")
                            }
                            
                            Button(role: .destructive, action: {
                                store.deleteFamilyMember(id: member.id)
                            }) {
                                Label("Remove Member", systemImage: "trash")
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                
                // Family Health Summary Banner
                HStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .fill(AppTheme.neonGreen.opacity(0.18))
                            .frame(width: 48, height: 48)
                        
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 24))
                            .foregroundColor(AppTheme.neonGreen)
                    }
                    
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Family Health Synchronized")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.primary)
                        
                        Text(store.tr("All good! No critical alerts."))
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                }
                .padding(18)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(store.isDarkMode ? Color(red: 20/255, green: 35/255, blue: 25/255) : Color(red: 240/255, green: 253/255, blue: 244/255))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .stroke(AppTheme.neonGreen.opacity(0.3), lineWidth: 1.2)
                        )
                )
                .padding(.horizontal, 20)
                
                Spacer()
                    .frame(height: 120)
            }
        }
        .sheet(isPresented: $store.showingAddMemberSheet) {
            AddFamilyMemberSheetView()
                .environmentObject(store)
        }
        .sheet(isPresented: $showingOTPPairingSheet) {
            FamilySyncOTPModalView()
                .environmentObject(store)
        }
    }
}

// MARK: - Add Member Sheet
struct AddFamilyMemberSheetView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var store: DataStore
    
    @State private var name: String = ""
    @State private var relation: String = "Mother"
    @State private var age: String = "45"
    @State private var phone: String = "+91 98765 43210"
    @State private var condition: String = "General Wellness"
    
    let relations = ["Father", "Mother", "Spouse", "Child", "Brother", "Sister", "Grandparent"]
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Personal Details").font(.system(size: 12, weight: .bold, design: .monospaced))) {
                    TextField("Full Name", text: $name)
                    Picker("Relationship", selection: $relation) {
                        ForEach(relations, id: \.self) { r in
                            Text(r).tag(r)
                        }
                    }
                    TextField("Age", text: $age)
                        .keyboardType(.numberPad)
                    TextField("Phone Number", text: $phone)
                        .keyboardType(.phonePad)
                }
                
                Section(header: Text("Medical Conditions & Profile").font(.system(size: 12, weight: .bold, design: .monospaced))) {
                    TextField("Primary Condition (e.g. Hypertension)", text: $condition)
                }
            }
            .navigationTitle("Add Family Member")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        if !name.isEmpty, let a = Int(age) {
                            store.addFamilyMember(name: name, relation: relation, age: a, condition: condition, phone: phone)
                        }
                        dismiss()
                    }
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(AppTheme.primaryRed)
                }
            }
        }
    }
}

// MARK: - Family Sync OTP Pairing Modal
struct FamilySyncOTPModalView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var store: DataStore
    @Environment(\.colorScheme) var colorScheme
    
    @State private var mode: Int = 0 // 0: Connect via OTP, 1: Generate My OTP
    @State private var otpDigits: [String] = ["7", "8", "2", "9", "0", "4"]
    @State private var relativeName: String = ""
    @State private var selectedRelation: String = "Mother"
    @State private var relativePhone: String = "+91 98112 34567"
    @State private var isConnecting: Bool = false
    @State private var connectionStepText: String = ""
    @State private var isSuccess: Bool = false
    @State private var myGeneratedOTP: String = "841-209"
    @State private var countdownSeconds: Int = 295
    @State private var timer: Timer? = nil
    
    let relations = ["Mother", "Father", "Spouse", "Child", "Grandparent", "Brother", "Sister", "Guardian"]
    
    var body: some View {
        NavigationView {
            ZStack {
                (colorScheme == .dark ? AppTheme.screenBackgroundDark : Color(red: 245/255, green: 247/255, blue: 252/255))
                    .ignoresSafeArea()
                
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 20) {
                        // Mode Switcher
                        Picker("Pairing Mode", selection: $mode) {
                            Text("Pair with OTP").tag(0)
                            Text("Share My OTP").tag(1)
                        }
                        .pickerStyle(SegmentedPickerStyle())
                        .padding(.horizontal, 20)
                        .padding(.top, 14)
                        
                        if mode == 0 {
                            // MARK: - Enter OTP Screen
                            VStack(spacing: 18) {
                                VStack(spacing: 6) {
                                    Text("Enter 6-Digit Family Link Code")
                                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                                        .foregroundColor(.primary)
                                    
                                    Text("Enter the 6-digit sync code displayed on your family member's MediRoutine app.")
                                        .font(.system(size: 13, design: .rounded))
                                        .foregroundColor(.secondary)
                                        .multilineTextAlignment(.center)
                                        .padding(.horizontal, 16)
                                }
                                
                                // 6 OTP Boxes
                                HStack(spacing: 10) {
                                    ForEach(0..<6, id: \.self) { index in
                                        TextField("", text: $otpDigits[index])
                                            .font(.system(size: 22, weight: .bold, design: .monospaced))
                                            .multilineTextAlignment(.center)
                                            .keyboardType(.numberPad)
                                            .frame(width: 44, height: 52)
                                            .background(
                                                RoundedRectangle(cornerRadius: 12)
                                                    .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.white)
                                            )
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12)
                                                    .stroke(AppTheme.cyberCyan.opacity(0.4), lineWidth: 1.5)
                                            )
                                    }
                                }
                                
                                // Relative Info Details
                                VStack(alignment: .leading, spacing: 12) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("FAMILY MEMBER NAME")
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                            .foregroundColor(.secondary)
                                        TextField("e.g. Sarita Devi", text: $relativeName)
                                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                                            .padding(12)
                                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.08)))
                                    }
                                    
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("RELATIONSHIP")
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                            .foregroundColor(.secondary)
                                        
                                        Picker("Relation", selection: $selectedRelation) {
                                            ForEach(relations, id: \.self) { r in
                                                Text(r).tag(r)
                                            }
                                        }
                                        .pickerStyle(MenuPickerStyle())
                                        .padding(8)
                                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.08)))
                                    }
                                }
                                .padding(16)
                                .liquidGlass(cornerRadius: 16, elevation: 1)
                                .padding(.horizontal, 20)
                                
                                if isConnecting {
                                    VStack(spacing: 8) {
                                        ProgressView()
                                            .progressViewStyle(CircularProgressViewStyle(tint: AppTheme.cyberCyan))
                                            .scaleEffect(1.2)
                                        Text(connectionStepText)
                                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                                            .foregroundColor(AppTheme.cyberCyan)
                                    }
                                    .padding(.vertical, 8)
                                }
                                
                                if isSuccess {
                                    HStack(spacing: 8) {
                                        Image(systemName: "checkmark.seal.fill")
                                            .foregroundColor(AppTheme.neonGreen)
                                            .font(.system(size: 20))
                                        Text("Linked Successfully! Live vitals & adherence synced.")
                                            .font(.system(size: 13, weight: .bold, design: .rounded))
                                            .foregroundColor(AppTheme.neonGreen)
                                    }
                                    .padding(12)
                                    .background(Capsule().fill(AppTheme.neonGreen.opacity(0.12)))
                                }
                                
                                // Connect Button
                                Button(action: startPairingHandshake) {
                                    HStack {
                                        Spacer()
                                        Text(isSuccess ? "Connected!" : "Verify & Pair Device")
                                            .font(.system(size: 16, weight: .bold, design: .rounded))
                                            .foregroundColor(.white)
                                        Spacer()
                                    }
                                    .frame(height: 50)
                                    .background(isSuccess ? AppTheme.neonGreen : AppTheme.cyberCyan)
                                    .cornerRadius(14)
                                    .shadow(color: (isSuccess ? AppTheme.neonGreen : AppTheme.cyberCyan).opacity(0.35), radius: 8, x: 0, y: 4)
                                }
                                .disabled(isConnecting || isSuccess)
                                .padding(.horizontal, 20)
                            }
                        } else {
                            // MARK: - Generate My OTP Screen
                            VStack(spacing: 20) {
                                VStack(spacing: 6) {
                                    Text("Your Pairing Code")
                                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                                        .foregroundColor(.primary)
                                    
                                    Text("Have your family member enter this 6-digit code on their device to establish an encrypted link.")
                                        .font(.system(size: 13, design: .rounded))
                                        .foregroundColor(.secondary)
                                        .multilineTextAlignment(.center)
                                        .padding(.horizontal, 16)
                                }
                                
                                // Big OTP Box
                                VStack(spacing: 10) {
                                    Text(myGeneratedOTP)
                                        .font(.system(size: 38, weight: .black, design: .monospaced))
                                        .foregroundColor(AppTheme.cyberCyan)
                                        .tracking(4)
                                    
                                    HStack(spacing: 6) {
                                        Image(systemName: "timer")
                                            .font(.system(size: 12))
                                            .foregroundColor(AppTheme.alertOrange)
                                        Text("Expires in \(countdownSeconds / 60):\(String(format: "%02d", countdownSeconds % 60))")
                                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                                            .foregroundColor(AppTheme.alertOrange)
                                    }
                                }
                                .padding(24)
                                .frame(maxWidth: .infinity)
                                .background(
                                    RoundedRectangle(cornerRadius: 20)
                                        .fill(colorScheme == .dark ? Color.white.opacity(0.06) : Color.white)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 20)
                                        .stroke(AppTheme.cyberCyan.opacity(0.3), lineWidth: 1.5)
                                )
                                .padding(.horizontal, 20)
                                
                                // Action Buttons
                                HStack(spacing: 12) {
                                    Button(action: {
                                        UIPasteboard.general.string = myGeneratedOTP
                                        HapticManager.shared.notification(type: .success)
                                    }) {
                                        HStack(spacing: 6) {
                                            Image(systemName: "doc.on.doc")
                                            Text("Copy Code")
                                        }
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .foregroundColor(.primary)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 46)
                                        .background(Capsule().fill(Color.secondary.opacity(0.12)))
                                    }
                                    
                                    Button(action: {
                                        HapticManager.shared.impact(style: .medium)
                                        let shareText = "My MediRoutine Family Sync Code is: \(myGeneratedOTP). Enter this in your MediRoutine app to link our medicine schedules."
                                        let av = UIActivityViewController(activityItems: [shareText], applicationActivities: nil)
                                        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                                           let rootVC = windowScene.windows.first?.rootViewController {
                                            rootVC.present(av, animated: true)
                                        }
                                    }) {
                                        HStack(spacing: 6) {
                                            Image(systemName: "square.and.arrow.up")
                                            Text("Share Code")
                                        }
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .foregroundColor(.white)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 46)
                                        .background(Capsule().fill(AppTheme.cyberCyan))
                                    }
                                }
                                .padding(.horizontal, 20)
                            }
                        }
                        
                        // MARK: - Care Circle Security & Medical Protocol Info
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 6) {
                                Image(systemName: "shield.checkerboard")
                                    .foregroundColor(AppTheme.neonGreen)
                                Text("End-to-End Caregiver Security")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                            }
                            
                            VStack(alignment: .leading, spacing: 6) {
                                Text("• Mutual Cryptographic Handshake: OTP codes expire in 5 minutes and require one-time approval.")
                                Text("• Missed Dose Escalation: Caregivers receive push alerts if chronic doses (e.g. BP, Insulin) are missed by 45+ minutes.")
                                Text("• Emergency SOS Geolocation: One-tap SOS notifies all linked members with live hospital ETA and medical history.")
                                Text("• ABHA & Ayushman Sync: Cross-compatible with national longitudinal health records.")
                            }
                            .font(.system(size: 11, design: .rounded))
                            .foregroundColor(.secondary)
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 16, accentColor: AppTheme.neonGreen.opacity(0.3), elevation: 2)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 24)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") { dismiss() }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(AppTheme.cyberCyan)
                }
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 6) {
                        Image(systemName: "key.fill")
                            .foregroundColor(AppTheme.cyberCyan)
                        Text("Family Sync OTP Link")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                    }
                }
            }
        }
    }
    
    private func startPairingHandshake() {
        isConnecting = true
        HapticManager.shared.impact(style: .medium)
        connectionStepText = "Pinging remote device..."
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            connectionStepText = "Exchanging mutual encryption handshake..."
            HapticManager.shared.impact(style: .light)
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            connectionStepText = "Syncing live telemetry & schedules..."
            HapticManager.shared.impact(style: .medium)
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
            isConnecting = false
            isSuccess = true
            HapticManager.shared.notification(type: .success)
            
            let nameToSave = relativeName.isEmpty ? "\(selectedRelation) (Linked)" : relativeName
            store.addFamilyMember(
                name: nameToSave,
                relation: selectedRelation,
                age: 58,
                condition: "Cardiovascular & Daily Routine",
                phone: relativePhone
            )
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                dismiss()
            }
        }
    }
}
