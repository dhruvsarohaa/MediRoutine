import SwiftUI

struct HealthInsuranceVaultView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var store: DataStore
    @Environment(\.colorScheme) var colorScheme
    
    @State private var selectedPolicyIndex: Int = 0
    @State private var showingAddPolicySheet: Bool = false
    @State private var showingECardModal: Bool = false
    @State private var cardFlip: Bool = false
    
    var body: some View {
        NavigationView {
            ZStack {
                (colorScheme == .dark ? AppTheme.screenBackgroundDark : Color(red: 245/255, green: 247/255, blue: 252/255))
                    .ignoresSafeArea()
                
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 20) {
                        // MARK: - Top Quick Summary Header
                        HStack(alignment: .center) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("HEALTH INSURANCE VAULT")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(AppTheme.cyberCyan)
                                
                                Text("Active Cover & Cards")
                                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                                    .foregroundColor(.primary)
                            }
                            
                            Spacer()
                            
                            Button(action: {
                                HapticManager.shared.impact(style: .medium)
                                showingAddPolicySheet = true
                            }) {
                                HStack(spacing: 5) {
                                    Image(systemName: "plus.circle.fill")
                                        .font(.system(size: 13, weight: .bold))
                                    Text("Add Policy")
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                }
                                .foregroundColor(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(AppTheme.primaryRed))
                                .shadow(color: AppTheme.primaryRed.opacity(0.3), radius: 4, x: 0, y: 2)
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 10)
                        
                        // MARK: - Interactive Horizontal Policy Cards Carousel
                        if store.insurancePolicies.isEmpty {
                            VStack(spacing: 12) {
                                Image(systemName: "shield.slash.fill")
                                    .font(.system(size: 40))
                                    .foregroundColor(.secondary)
                                Text("No Health Insurance Added Yet")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                Text("Store your family mediclaim, TPA card, and policy number for instant cashless hospital approvals.")
                                    .font(.system(size: 12, design: .rounded))
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 24)
                                
                                Button(action: { showingAddPolicySheet = true }) {
                                    Text("+ Add First Policy")
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 8)
                                        .background(Capsule().fill(AppTheme.primaryRed))
                                }
                            }
                            .padding(.vertical, 40)
                            .frame(maxWidth: .infinity)
                            .liquidGlass(cornerRadius: 18, elevation: 2)
                            .padding(.horizontal, 16)
                        } else {
                            TabView(selection: $selectedPolicyIndex) {
                                ForEach(store.insurancePolicies.indices, id: \.self) { idx in
                                    let policy = store.insurancePolicies[idx]
                                    InsuranceCard3DView(policy: policy) {
                                        HapticManager.shared.impact(style: .light)
                                        showingECardModal = true
                                    }
                                    .tag(idx)
                                    .padding(.horizontal, 18)
                                }
                            }
                            .tabViewStyle(PageTabViewStyle(indexDisplayMode: .automatic))
                            .frame(height: 230)
                            
                            // MARK: - Selected Policy Detailed Breakdown
                            if store.insurancePolicies.indices.contains(selectedPolicyIndex) {
                                let activePolicy = store.insurancePolicies[selectedPolicyIndex]
                                PolicyDetailsSectionView(
                                    policy: activePolicy,
                                    onShowECard: { showingECardModal = true },
                                    onDelete: {
                                        store.deleteInsurancePolicy(id: activePolicy.id)
                                        if selectedPolicyIndex >= store.insurancePolicies.count {
                                            selectedPolicyIndex = max(store.insurancePolicies.count - 1, 0)
                                        }
                                    }
                                )
                                .padding(.horizontal, 16)
                            }
                        }
                        
                        // MARK: - Cashless Hospital Claim Quick Guide
                        CashlessClaimGuideCard()
                            .padding(.horizontal, 16)
                            .padding(.bottom, 24)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") {
                        dismiss()
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(AppTheme.primaryRed)
                }
                
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 6) {
                        Image(systemName: "shield.checkered")
                            .foregroundColor(AppTheme.cyberCyan)
                        Text("Health Insurance")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                    }
                }
            }
            .sheet(isPresented: $showingAddPolicySheet) {
                AddNewInsurancePolicySheet()
                    .environmentObject(store)
            }
            .sheet(isPresented: $showingECardModal) {
                if store.insurancePolicies.indices.contains(selectedPolicyIndex) {
                    DigitalInsuranceECardModal(policy: store.insurancePolicies[selectedPolicyIndex])
                }
            }
        }
    }
}

// MARK: - 3D Styled Insurance Credit Card
struct InsuranceCard3DView: View {
    let policy: HealthInsurancePolicy
    var onTapCard: () -> Void
    
    var body: some View {
        Button(action: onTapCard) {
            ZStack {
                // Card Gradient Background
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(hex: policy.cardColorHex),
                                Color(hex: policy.cardColorHex).opacity(0.8),
                                Color.black.opacity(0.7)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.white.opacity(0.25), lineWidth: 1)
                    )
                    .shadow(color: Color(hex: policy.cardColorHex).opacity(0.4), radius: 10, x: 0, y: 5)
                
                // Holographic pattern decoration
                HStack {
                    Spacer()
                    Circle()
                        .fill(Color.white.opacity(0.08))
                        .frame(width: 220, height: 220)
                        .offset(x: 60, y: -40)
                }
                .clipped()
                
                // Card Content Layout
                VStack(alignment: .leading, spacing: 0) {
                    // Top: Insurer & Cashless Chip
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(policy.insurerName.uppercased())
                                .font(.system(size: 12, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                                .lineLimit(1)
                            
                            Text(policy.planName)
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.85))
                                .lineLimit(1)
                        }
                        
                        Spacer()
                        
                        // EMV Gold Chip & Contactless Wave
                        HStack(spacing: 6) {
                            Image(systemName: "wave.3.right")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white.opacity(0.8))
                            
                            ZStack {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(LinearGradient(colors: [Color(red: 235/255, green: 190/255, blue: 90/255), Color(red: 190/255, green: 140/255, blue: 50/255)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .frame(width: 28, height: 20)
                                RoundedRectangle(cornerRadius: 2)
                                    .stroke(Color.black.opacity(0.3), lineWidth: 0.5)
                                    .frame(width: 24, height: 16)
                            }
                        }
                    }
                    
                    Spacer()
                    
                    // Center: Formatted Policy Number
                    Text(policy.policyNumber)
                        .font(.system(size: 16, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white)
                        .kerning(1.5)
                        .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 1)
                    
                    Spacer()
                    
                    // Bottom Row: Holder, Sum Insured & Valid Till
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("INSURED MEMBER")
                                .font(.system(size: 8, weight: .bold, design: .monospaced))
                                .foregroundColor(.white.opacity(0.7))
                            Text(policy.policyHolderName)
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                                .lineLimit(1)
                        }
                        
                        Spacer()
                        
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("SUM INSURED")
                                .font(.system(size: 8, weight: .bold, design: .monospaced))
                                .foregroundColor(.white.opacity(0.7))
                            Text(policy.sumInsured)
                                .font(.system(size: 13, weight: .heavy, design: .rounded))
                                .foregroundColor(.white)
                        }
                    }
                }
                .padding(16)
            }
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Policy Details Breakdown Component
struct PolicyDetailsSectionView: View {
    let policy: HealthInsurancePolicy
    var onShowECard: () -> Void
    var onDelete: () -> Void
    
    var body: some View {
        VStack(spacing: 14) {
            // Action Bar: e-Card & Emergency Call
            HStack(spacing: 10) {
                Button(action: onShowECard) {
                    HStack(spacing: 6) {
                        Image(systemName: "qrcode")
                            .font(.system(size: 14, weight: .bold))
                        Text("Show Digital e-Card")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(AppTheme.cyberCyan))
                }
                
                if let url = URL(string: "tel://\(policy.cashlessHelpline.replacingOccurrences(of: " ", with: ""))") {
                    Link(destination: url) {
                        HStack(spacing: 6) {
                            Image(systemName: "phone.fill")
                                .font(.system(size: 12, weight: .bold))
                            Text("TPA 24x7")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 12).fill(AppTheme.neonGreen))
                    }
                }
            }
            
            // Detail Grid
            VStack(spacing: 10) {
                PolicyDetailRow(icon: "building.2.crop.circle.fill", label: "Third Party Administrator (TPA)", value: policy.tpaName, color: AppTheme.infoBlue)
                Divider()
                PolicyDetailRow(icon: "person.text.rectangle.fill", label: "TPA Member ID", value: policy.tpaIdNumber, color: AppTheme.quantumPurple)
                Divider()
                PolicyDetailRow(icon: "cross.case.fill", label: "Network Hospitals", value: "\(policy.networkHospitalsCount)+ Cashless Hospitals", color: AppTheme.neonGreen)
                Divider()
                PolicyDetailRow(icon: "bed.double.fill", label: "Room Rent Eligibility", value: policy.roomRentLimit, color: AppTheme.alertOrange)
                Divider()
                PolicyDetailRow(icon: "percent", label: "Copay Terms", value: policy.copayPercentage, color: AppTheme.cyberCyan)
                Divider()
                PolicyDetailRow(icon: "calendar.badge.clock", label: "Pre/Post Hospitalization", value: "\(policy.preHospitalizationDays) Days Pre • \(policy.postHospitalizationDays) Days Post", color: AppTheme.primaryRed)
            }
            .padding(14)
            .liquidGlass(cornerRadius: 16, elevation: 3)
            
            // Covered Family Members List
            VStack(alignment: .leading, spacing: 8) {
                Text("COVERED FAMILY MEMBERS")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.secondary)
                
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(policy.coveredMembers, id: \.self) { member in
                            HStack(spacing: 5) {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 11))
                                    .foregroundColor(AppTheme.neonGreen)
                                Text(member)
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.secondary.opacity(0.12)))
                        }
                    }
                }
            }
            .padding(14)
            .liquidGlass(cornerRadius: 16, elevation: 2)
            
            // Delete Policy Button
            Button(role: .destructive, action: onDelete) {
                HStack(spacing: 6) {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 11))
                    Text("Delete Policy from Vault")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                }
                .foregroundColor(AppTheme.primaryRed)
                .padding(.vertical, 8)
            }
        }
    }
}

struct PolicyDetailRow: View {
    let icon: String
    let label: String
    let value: String
    let color: Color
    
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(color)
                .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundColor(.secondary)
                Text(value)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(.primary)
            }
            
            Spacer()
        }
    }
}

// MARK: - Cashless Claim Guide Card
struct CashlessClaimGuideCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "info.circle.fill")
                    .foregroundColor(AppTheme.cyberCyan)
                Text("How to Avail 100% Cashless Treatment")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
            }
            
            VStack(alignment: .leading, spacing: 8) {
                StepBullet(num: "1", text: "Planned Admission: Inform the hospital TPA desk 48 hours in advance.")
                StepBullet(num: "2", text: "Emergency Admission: Show your digital e-card within 24 hours of admission.")
                StepBullet(num: "3", text: "Carry Original Government Photo ID (Aadhaar / Voter ID) + Policy Document.")
                StepBullet(num: "4", text: "Hospital submits pre-authorization directly to TPA for immediate approval.")
            }
        }
        .padding(14)
        .liquidGlass(cornerRadius: 16, accentColor: AppTheme.cyberCyan.opacity(0.3), elevation: 2)
    }
}

struct StepBullet: View {
    let num: String
    let text: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(num)
                .font(.system(size: 10, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .frame(width: 18, height: 18)
                .background(Circle().fill(AppTheme.cyberCyan))
            
            Text(text)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(.primary)
        }
    }
}

// MARK: - Digital e-Card Fullscreen Modal
struct DigitalInsuranceECardModal: View {
    @Environment(\.dismiss) var dismiss
    let policy: HealthInsurancePolicy
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.black.opacity(0.92).ignoresSafeArea()
                
                VStack(spacing: 24) {
                    Text("Hospital TPA Verification Pass")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(AppTheme.cyberCyan)
                    
                    InsuranceCard3DView(policy: policy) { }
                        .padding(.horizontal, 20)
                    
                    // QR Code for Fast Hospital TPA Scanner
                    VStack(spacing: 8) {
                        Image(systemName: "qrcode")
                            .font(.system(size: 120))
                            .foregroundColor(.white)
                            .padding(16)
                            .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.12)))
                        
                        Text("Scan at Hospital Cashless Desk")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.8))
                        
                        Text("Policy: \(policy.policyNumber)")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundColor(AppTheme.cyberCyan)
                    }
                    
                    Spacer()
                }
                .padding(.top, 20)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                }
            }
        }
    }
}

// MARK: - Add New Health Insurance Policy Modal Form
struct AddNewInsurancePolicySheet: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var store: DataStore
    
    @State private var insurerName: String = ""
    @State private var policyNumber: String = ""
    @State private var planName: String = ""
    @State private var policyHolderName: String = ""
    @State private var sumInsured: String = "₹10,00,000"
    @State private var tpaName: String = ""
    @State private var tpaIdNumber: String = ""
    @State private var cashlessHelpline: String = ""
    @State private var networkHospitalsCount: String = "12000"
    @State private var roomRentLimit: String = "Single Private A/C Room"
    @State private var copayPercentage: String = "0%"
    @State private var coveredMembersInput: String = "Self, Spouse, Children"
    @State private var cardColorHex: String = "0284C7"
    
    let colorPalette: [(String, String)] = [
        ("0284C7", "Sky Blue"),
        ("7C3AED", "Purple"),
        ("059669", "Emerald"),
        ("DC2626", "Crimson"),
        ("EA580C", "Amber")
    ]
    
    var isFormValid: Bool {
        !insurerName.trimmingCharacters(in: .whitespaces).isEmpty &&
        !policyNumber.trimmingCharacters(in: .whitespaces).isEmpty &&
        !policyHolderName.trimmingCharacters(in: .whitespaces).isEmpty
    }
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Insurance Company & Plan")) {
                    TextField("e.g. Star Health / HDFC ERGO / Care", text: $insurerName)
                    TextField("Policy Number (e.g. POL-2026-8819)", text: $policyNumber)
                    TextField("Plan Name (e.g. Comprehensive Family)", text: $planName)
                    TextField("Primary Insured Member Name", text: $policyHolderName)
                    TextField("Sum Insured (e.g. ₹15,00,000)", text: $sumInsured)
                }
                
                Section(header: Text("TPA & Cashless Hospitalization")) {
                    TextField("TPA Name (e.g. Medi Assist / Vidal Health)", text: $tpaName)
                    TextField("TPA Member ID (e.g. MA-90218)", text: $tpaIdNumber)
                    TextField("Cashless Helpline Number", text: $cashlessHelpline)
                        .keyboardType(.phonePad)
                    TextField("Network Hospitals Count", text: $networkHospitalsCount)
                        .keyboardType(.numberPad)
                    TextField("Room Rent Cap (e.g. Single Private Room)", text: $roomRentLimit)
                    TextField("Copay (e.g. 0% / 10%)", text: $copayPercentage)
                }
                
                Section(header: Text("Covered Members & Card Theme")) {
                    TextField("Covered Members (comma separated)", text: $coveredMembersInput)
                    
                    Picker("Card Color Theme", selection: $cardColorHex) {
                        ForEach(colorPalette, id: \.0) { hex, name in
                            HStack {
                                Circle().fill(Color(hex: hex)).frame(width: 14, height: 14)
                                Text(name)
                            }
                            .tag(hex)
                        }
                    }
                }
            }
            .navigationTitle("Add Health Insurance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save Policy") {
                        savePolicy()
                    }
                    .font(.system(size: 14, weight: .bold))
                    .disabled(!isFormValid)
                }
            }
        }
    }
    
    private func savePolicy() {
        let members = coveredMembersInput.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let newPol = HealthInsurancePolicy(
            insurerName: insurerName.trimmingCharacters(in: .whitespaces),
            policyNumber: policyNumber.trimmingCharacters(in: .whitespaces),
            planName: planName.isEmpty ? "Standard Mediclaim" : planName,
            policyHolderName: policyHolderName.trimmingCharacters(in: .whitespaces),
            sumInsured: sumInsured.isEmpty ? "₹10,00,000" : sumInsured,
            remainingBalance: sumInsured.isEmpty ? "₹10,00,000" : sumInsured,
            tpaName: tpaName.isEmpty ? "In-House Cashless Desk" : tpaName,
            tpaIdNumber: tpaIdNumber.isEmpty ? "MA-\(Int.random(in: 100000...999999))" : tpaIdNumber,
            cashlessHelpline: cashlessHelpline.isEmpty ? "1800 425 2255" : cashlessHelpline,
            networkHospitalsCount: Int(networkHospitalsCount) ?? 10000,
            coveredMembers: members.isEmpty ? [policyHolderName] : members,
            roomRentLimit: roomRentLimit.isEmpty ? "Single Private Room" : roomRentLimit,
            copayPercentage: copayPercentage.isEmpty ? "0%" : copayPercentage,
            cardColorHex: cardColorHex,
            isEmergencyCashlessActive: true
        )
        store.addInsurancePolicy(newPol)
        dismiss()
    }
}
