import SwiftUI

struct GovtHealthSchemesView: View {
    @EnvironmentObject var store: DataStore
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) var colorScheme
    
    @State private var selectedCategory: String = "All"
    @State private var searchText: String = ""
    @State private var detailScheme: GovtHealthScheme? = nil
    
    let categories = ["All", "Insurance", "Generic Meds", "Maternal/Child", "Elderly", "Digital Health"]
    
    var filteredSchemes: [GovtHealthScheme] {
        store.govtSchemes.filter { scheme in
            let matchesCategory = (selectedCategory == "All" || scheme.category == selectedCategory)
            let matchesSearch = searchText.isEmpty ||
                scheme.name.localizedCaseInsensitiveContains(searchText) ||
                scheme.acronym.localizedCaseInsensitiveContains(searchText) ||
                scheme.summary.localizedCaseInsensitiveContains(searchText)
            return matchesCategory && matchesSearch
        }
    }
    
    var body: some View {
        NavigationView {
            ZStack {
                (colorScheme == .dark ? Color(red: 14/255, green: 18/255, blue: 30/255) : Color(red: 247/255, green: 249/255, blue: 253/255))
                    .ignoresSafeArea()
                
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        // MARK: - Official Government Header Banner
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text("GOVT. OF INDIA HEALTHCARE")
                                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                                            .foregroundColor(Color(red: 245/255, green: 158/255, blue: 11/255))
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(Capsule().fill(Color(red: 245/255, green: 158/255, blue: 11/255).opacity(0.15)))
                                        
                                        HStack(spacing: 3) {
                                            Circle().fill(AppTheme.neonGreen).frame(width: 5, height: 5)
                                            Text("ACTIVE 2026")
                                                .font(.system(size: 9, weight: .heavy, design: .rounded))
                                                .foregroundColor(AppTheme.neonGreen)
                                        }
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(AppTheme.neonGreen.opacity(0.12)))
                                    }
                                    
                                    Text("National Health Welfare")
                                        .font(.system(size: 22, weight: .bold, design: .rounded))
                                        .foregroundColor(.primary)
                                    
                                    Text("Ayushman Bharat, Jan Aushadhi & Cashless Hospitalization")
                                        .font(.system(size: 12, weight: .medium, design: .rounded))
                                        .foregroundColor(.secondary)
                                }
                                
                                Spacer()
                                
                                ZStack {
                                    Circle()
                                        .fill(
                                            LinearGradient(
                                                colors: [Color(red: 245/255, green: 158/255, blue: 11/255), Color(red: 16/255, green: 185/255, blue: 129/255)],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .frame(width: 44, height: 44)
                                        .shadow(color: Color(red: 245/255, green: 158/255, blue: 11/255).opacity(0.35), radius: 6, x: 0, y: 3)
                                    
                                    Image(systemName: "building.columns.fill")
                                        .font(.system(size: 20))
                                        .foregroundColor(.white)
                                }
                            }
                            
                            // Live Search Bar
                            HStack(spacing: 8) {
                                Image(systemName: "magnifyingglass")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(Color(red: 245/255, green: 158/255, blue: 11/255))
                                
                                TextField("Search Ayushman, Jan Aushadhi, ABHA...", text: $searchText)
                                    .font(.system(size: 13, weight: .medium, design: .rounded))
                                
                                if !searchText.isEmpty {
                                    Button(action: { searchText = "" }) {
                                        Image(systemName: "xmark.circle.fill")
                                            .foregroundColor(.secondary)
                                            .font(.system(size: 14))
                                    }
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(colorScheme == .dark ? Color(red: 24/255, green: 32/255, blue: 50/255) : Color.white)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(Color.secondary.opacity(0.15), lineWidth: 1)
                                    )
                            )
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 20, accentColor: Color(red: 245/255, green: 158/255, blue: 11/255), elevation: 3)
                        .padding(.horizontal, 16)
                        .padding(.top, 4)
                        
                        // MARK: - Category Filter Strip
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 7) {
                                ForEach(categories, id: \.self) { cat in
                                    Button(action: {
                                        HapticManager.shared.impact(style: .light)
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.72)) {
                                            selectedCategory = cat
                                        }
                                    }) {
                                        Text(cat)
                                            .font(.system(size: 11, weight: .bold, design: .rounded))
                                            .foregroundColor(selectedCategory == cat ? .white : .primary)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 7)
                                            .background(
                                                Capsule()
                                                    .fill(
                                                        selectedCategory == cat
                                                        ? Color(red: 245/255, green: 158/255, blue: 11/255)
                                                        : (colorScheme == .dark ? Color(red: 26/255, green: 34/255, blue: 54/255) : Color.white)
                                                    )
                                            )
                                            .overlay(
                                                Capsule().stroke(selectedCategory == cat ? Color.clear : Color.secondary.opacity(0.18), lineWidth: 1)
                                            )
                                            .shadow(color: selectedCategory == cat ? Color(red: 245/255, green: 158/255, blue: 11/255).opacity(0.3) : Color.clear, radius: 4, x: 0, y: 2)
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                        
                        // MARK: - Hero Interactive Card: Ayushman Bharat (PM-JAY)
                        if selectedCategory == "All" || selectedCategory == "Insurance" {
                            if let ayushman = store.govtSchemes.first(where: { $0.acronym == "AB-PMJAY" }) {
                                Button(action: {
                                    HapticManager.shared.impact(style: .medium)
                                    detailScheme = ayushman
                                }) {
                                    VStack(alignment: .leading, spacing: 10) {
                                        HStack(alignment: .top) {
                                            VStack(alignment: .leading, spacing: 2) {
                                                HStack(spacing: 5) {
                                                    Text("FLAGSHIP NATIONAL SCHEME")
                                                        .font(.system(size: 9, weight: .heavy, design: .rounded))
                                                        .foregroundColor(Color(red: 254/255, green: 243/255, blue: 199/255))
                                                    
                                                    Text("•")
                                                        .foregroundColor(.white.opacity(0.6))
                                                    
                                                    Text("100% CASHLESS")
                                                        .font(.system(size: 9, weight: .bold, design: .rounded))
                                                        .foregroundColor(Color(red: 167/255, green: 243/255, blue: 208/255))
                                                }
                                                
                                                Text(ayushman.name)
                                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                                    .foregroundColor(.white)
                                                    .multilineTextAlignment(.leading)
                                            }
                                            
                                            Spacer()
                                            
                                            Text(ayushman.coverageAmount)
                                                .font(.system(size: 13, weight: .heavy, design: .rounded))
                                                .foregroundColor(Color(red: 254/255, green: 243/255, blue: 199/255))
                                                .padding(.horizontal, 9)
                                                .padding(.vertical, 4)
                                                .background(Capsule().fill(Color.black.opacity(0.25)))
                                        }
                                        
                                        Text(ayushman.summary)
                                            .font(.system(size: 11, weight: .medium, design: .rounded))
                                            .foregroundColor(.white.opacity(0.92))
                                            .lineLimit(3)
                                            .multilineTextAlignment(.leading)
                                        
                                        Divider()
                                            .background(Color.white.opacity(0.25))
                                        
                                        HStack {
                                            HStack(spacing: 4) {
                                                Image(systemName: "cross.case.fill")
                                                    .font(.system(size: 11))
                                                Text("27,000+ Empanelled Hospitals")
                                                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                                            }
                                            .foregroundColor(.white.opacity(0.95))
                                            
                                            Spacer()
                                            
                                            HStack(spacing: 3) {
                                                Text("How to Avail")
                                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                                Image(systemName: "chevron.right")
                                                    .font(.system(size: 9, weight: .bold))
                                            }
                                            .foregroundColor(Color(red: 245/255, green: 158/255, blue: 11/255))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(Capsule().fill(Color.white))
                                        }
                                    }
                                    .padding(14)
                                    .background(
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                                .fill(
                                                    LinearGradient(
                                                        colors: [
                                                            Color(red: 217/255, green: 119/255, blue: 6/255),
                                                            Color(red: 180/255, green: 83/255, blue: 9/255),
                                                            Color(red: 15/255, green: 118/255, blue: 110/255)
                                                        ],
                                                        startPoint: .topLeading,
                                                        endPoint: .bottomTrailing
                                                    )
                                                )
                                            
                                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                                .stroke(Color.white.opacity(0.3), lineWidth: 1.2)
                                        }
                                        .shadow(color: Color(red: 217/255, green: 119/255, blue: 6/255).opacity(0.35), radius: 8, x: 0, y: 4)
                                    )
                                    .padding(.horizontal, 16)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                        
                        // MARK: - List of Schemes
                        VStack(spacing: 10) {
                            ForEach(filteredSchemes) { scheme in
                                SchemeCardRow(scheme: scheme) {
                                    HapticManager.shared.impact(style: .medium)
                                    detailScheme = scheme
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        
                        // National Helpline Card
                        HStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(Color(red: 16/255, green: 185/255, blue: 129/255).opacity(0.16))
                                    .frame(width: 38, height: 38)
                                Image(systemName: "phone.badge.checkmark")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(Color(red: 16/255, green: 185/255, blue: 129/255))
                            }
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text("National Health Helpline: 14555")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundColor(.primary)
                                Text("24x7 Toll-Free Multi-Language Support for Ayushman & Jan Aushadhi")
                                    .font(.system(size: 10, weight: .medium, design: .rounded))
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            Button(action: {
                                if let url = URL(string: "tel://14555") {
                                    UIApplication.shared.open(url)
                                }
                            }) {
                                Text("Call")
                                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(Color(red: 16/255, green: 185/255, blue: 129/255)))
                            }
                        }
                        .padding(12)
                        .liquidGlass(cornerRadius: 16, accentColor: Color(red: 16/255, green: 185/255, blue: 129/255), elevation: 2)
                        .padding(.horizontal, 16)
                        
                        // MARK: - Legal Rights & Statutory Healthcare Provisions
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 6) {
                                Image(systemName: "building.columns.fill")
                                    .foregroundColor(Color(red: 245/255, green: 158/255, blue: 11/255))
                                Text("Statutory Patient Rights & Price Ceilings")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                            }
                            
                            VStack(alignment: .leading, spacing: 8) {
                                Text("• Right to Generic Prescriptions (NMC Gazette Regulation 2023): Registered Medical Practitioners (RMPs) are statutorily required to write drug names in legible generic capitals. Overcharging or refusing generic alternatives can be reported to the State Medical Council.")
                                Text("• DPCO Price Control Caps (NPPA 2013-2026): 900+ essential drug formulations (including Metformin, Paracetamol, Atorvastatin, and Insulins) have government-capped ceiling prices. It is an offense under the Essential Commodities Act to sell above MRP.")
                                Text("• Emergency Stabilization Under Article 21: Empanelled hospitals cannot deny emergency triage or immediate life support to patients while awaiting payment clearances.")
                                Text("• ABDM Consent Management: Your ABHA digital health records cannot be shared without explicit multi-factor electronic consent. You retain the right to revoke data access at any time.")
                            }
                            .font(.system(size: 11, design: .rounded))
                            .foregroundColor(.secondary)
                            .lineSpacing(3)
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 16, accentColor: Color(red: 245/255, green: 158/255, blue: 11/255).opacity(0.3), elevation: 2)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 24)
                    }
                }
            }
            .navigationTitle("Govt Schemes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") {
                        dismiss()
                    }
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(AppTheme.primaryRed)
                }
            }
            .sheet(item: $detailScheme) { scheme in
                GovtSchemeDetailView(scheme: scheme)
            }
        }
    }
}

// MARK: - Scheme Card Row
struct SchemeCardRow: View {
    @Environment(\.colorScheme) var colorScheme
    let scheme: GovtHealthScheme
    let action: () -> Void
    
    var accentColor: Color {
        Color(hex: scheme.badgeColorHex)
    }
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(accentColor.opacity(colorScheme == .dark ? 0.22 : 0.12))
                        .frame(width: 44, height: 44)
                    
                    Image(systemName: scheme.iconName)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(accentColor)
                }
                
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(scheme.acronym)
                            .font(.system(size: 13, weight: .heavy, design: .rounded))
                            .foregroundColor(.primary)
                        
                        Text(scheme.coverageAmount)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(accentColor)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(accentColor.opacity(0.12)))
                    }
                    
                    Text(scheme.name)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                    
                    Text(scheme.ministry)
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .foregroundColor(.secondary.opacity(0.75))
                        .lineLimit(1)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.secondary.opacity(0.7))
            }
            .padding(12)
            .liquidGlass(cornerRadius: 16, accentColor: accentColor, elevation: 2)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Interactive Government Scheme Detail View
struct GovtSchemeDetailView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) var colorScheme
    let scheme: GovtHealthScheme
    
    @State private var checkedItems: Set<String> = []
    @State private var activeStepIndex: Int = 0
    @State private var showingEligibilitySuccess: Bool = false
    
    var accentColor: Color {
        Color(hex: scheme.badgeColorHex)
    }
    
    var eligibilityScorePercentage: Int {
        guard !scheme.eligibilityChecklist.isEmpty else { return 100 }
        return Int((Double(checkedItems.count) / Double(scheme.eligibilityChecklist.count)) * 100)
    }
    
    var body: some View {
        NavigationView {
            ZStack {
                (colorScheme == .dark ? Color(red: 14/255, green: 18/255, blue: 30/255) : Color(red: 247/255, green: 249/255, blue: 253/255))
                    .ignoresSafeArea()
                
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        // MARK: - Header Hero Card
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                HStack(spacing: 5) {
                                    Image(systemName: "checkmark.seal.fill")
                                        .font(.system(size: 11))
                                    Text("OFFICIAL GOVT INITIATIVE")
                                        .font(.system(size: 9, weight: .heavy, design: .rounded))
                                }
                                .foregroundColor(accentColor)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(accentColor.opacity(0.12)))
                                
                                Spacer()
                                
                                Text(scheme.coverageAmount)
                                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(accentColor))
                            }
                            
                            Text(scheme.name)
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundColor(.primary)
                            
                            Text(scheme.ministry)
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundColor(.secondary)
                            
                            Divider()
                            
                            Text(scheme.fullDescription)
                                .font(.system(size: 12, weight: .regular, design: .rounded))
                                .foregroundColor(.primary.opacity(0.85))
                                .lineSpacing(3)
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 18, accentColor: accentColor, elevation: 3)
                        .padding(.horizontal, 16)
                        .padding(.top, 6)
                        
                        // MARK: - Key Benefits Section
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Key Highlights & Coverage")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundColor(.primary)
                            
                            VStack(spacing: 7) {
                                ForEach(scheme.keyBenefits, id: \.self) { benefit in
                                    HStack(alignment: .top, spacing: 8) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 13))
                                            .foregroundColor(accentColor)
                                            .padding(.top, 1)
                                        
                                        Text(benefit)
                                            .font(.system(size: 11, weight: .medium, design: .rounded))
                                            .foregroundColor(.primary)
                                            .fixedSize(horizontal: false, vertical: true)
                                        
                                        Spacer()
                                    }
                                }
                            }
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 16, accentColor: accentColor, elevation: 2)
                        .padding(.horizontal, 16)
                        
                        // MARK: - Interactive Beneficiary Eligibility Checklist
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Interactive Eligibility Check")
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .foregroundColor(.primary)
                                    Text("Tap to test if your family qualifies:")
                                        .font(.system(size: 10, weight: .medium, design: .rounded))
                                        .foregroundColor(.secondary)
                                }
                                
                                Spacer()
                                
                                HStack(spacing: 3) {
                                    Text("\(eligibilityScorePercentage)%")
                                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                                    Text("Eligible")
                                        .font(.system(size: 9, weight: .bold, design: .rounded))
                                }
                                .foregroundColor(eligibilityScorePercentage >= 60 ? AppTheme.neonGreen : accentColor)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill((eligibilityScorePercentage >= 60 ? AppTheme.neonGreen : accentColor).opacity(0.14)))
                            }
                            
                            VStack(spacing: 8) {
                                ForEach(scheme.eligibilityChecklist, id: \.self) { criteria in
                                    let isChecked = checkedItems.contains(criteria)
                                    Button(action: {
                                        HapticManager.shared.impact(style: .light)
                                        withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                                            if isChecked {
                                                checkedItems.remove(criteria)
                                            } else {
                                                checkedItems.insert(criteria)
                                            }
                                        }
                                    }) {
                                        HStack(spacing: 10) {
                                            Image(systemName: isChecked ? "checkmark.square.fill" : "square")
                                                .font(.system(size: 16, weight: .bold))
                                                .foregroundColor(isChecked ? accentColor : .secondary)
                                            
                                            Text(criteria)
                                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                                .foregroundColor(isChecked ? .primary : .secondary)
                                                .multilineTextAlignment(.leading)
                                            
                                            Spacer()
                                        }
                                        .padding(.vertical, 4)
                                    }
                                    .buttonStyle(PlainButtonStyle())
                                }
                            }
                            
                            if eligibilityScorePercentage >= 60 {
                                HStack(spacing: 6) {
                                    Image(systemName: "sparkles")
                                        .foregroundColor(AppTheme.neonGreen)
                                    Text("Congratulations! Your household appears eligible for full benefits.")
                                        .font(.system(size: 10, weight: .bold, design: .rounded))
                                        .foregroundColor(AppTheme.neonGreen)
                                }
                                .padding(8)
                                .background(RoundedRectangle(cornerRadius: 10).fill(AppTheme.neonGreen.opacity(0.12)))
                            }
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 16, accentColor: accentColor, elevation: 2)
                        .padding(.horizontal, 16)
                        
                        // MARK: - Required Documents
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Documents Required")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundColor(.primary)
                            
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(scheme.documentsRequired, id: \.self) { doc in
                                        HStack(spacing: 5) {
                                            Image(systemName: "doc.text.fill")
                                                .font(.system(size: 11))
                                                .foregroundColor(accentColor)
                                            Text(doc)
                                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                                .foregroundColor(.primary)
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Capsule().fill(accentColor.opacity(0.12)))
                                    }
                                }
                            }
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 16, accentColor: accentColor, elevation: 2)
                        .padding(.horizontal, 16)
                        
                        // MARK: - Interactive Step-by-Step "How to Avail" Guide
                        VStack(alignment: .leading, spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Step-by-Step: How to Avail")
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundColor(.primary)
                                Text("Follow these official steps to claim benefits:")
                                    .font(.system(size: 10, weight: .medium, design: .rounded))
                                    .foregroundColor(.secondary)
                            }
                            
                            VStack(spacing: 12) {
                                ForEach(Array(scheme.stepsToAvail.enumerated()), id: \.element.id) { index, step in
                                    HStack(alignment: .top, spacing: 10) {
                                        // Step Number Circle
                                        ZStack {
                                            Circle()
                                                .fill(accentColor)
                                                .frame(width: 24, height: 24)
                                                .shadow(color: accentColor.opacity(0.35), radius: 3, x: 0, y: 1)
                                            
                                            Text("\(index + 1)")
                                                .font(.system(size: 11, weight: .heavy, design: .rounded))
                                                .foregroundColor(.white)
                                        }
                                        
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(step.title)
                                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                                .foregroundColor(.primary)
                                            
                                            Text(step.detail)
                                                .font(.system(size: 10, weight: .regular, design: .rounded))
                                                .foregroundColor(.secondary)
                                                .lineSpacing(2)
                                                .fixedSize(horizontal: false, vertical: true)
                                            
                                            if let tip = step.tip {
                                                HStack(spacing: 4) {
                                                    Image(systemName: "lightbulb.fill")
                                                        .font(.system(size: 9))
                                                        .foregroundColor(Color(red: 245/255, green: 158/255, blue: 11/255))
                                                    Text(tip)
                                                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                                                        .foregroundColor(.secondary)
                                                }
                                                .padding(.top, 2)
                                            }
                                        }
                                        
                                        Spacer()
                                    }
                                    
                                    if index < scheme.stepsToAvail.count - 1 {
                                        HStack {
                                            Rectangle()
                                                .fill(accentColor.opacity(0.35))
                                                .frame(width: 2, height: 16)
                                                .padding(.leading, 11)
                                            Spacer()
                                        }
                                    }
                                }
                            }
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 18, accentColor: accentColor, elevation: 3)
                        .padding(.horizontal, 16)
                        
                        // MARK: - Direct Action Buttons
                        VStack(spacing: 8) {
                            Button(action: {
                                if let url = URL(string: "tel://\(scheme.tollFreeHelpline)") {
                                    UIApplication.shared.open(url)
                                }
                            }) {
                                HStack(spacing: 6) {
                                    Image(systemName: "phone.fill")
                                        .font(.system(size: 13))
                                    Text("Call Official Helpline (\(scheme.tollFreeHelpline))")
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                }
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Capsule().fill(accentColor))
                                .shadow(color: accentColor.opacity(0.35), radius: 6, x: 0, y: 3)
                            }
                            
                            Button(action: {
                                if let url = URL(string: scheme.officialPortalURL) {
                                    UIApplication.shared.open(url)
                                }
                            }) {
                                HStack(spacing: 6) {
                                    Image(systemName: "safari.fill")
                                        .font(.system(size: 13))
                                    Text("Visit Official Portal: \(scheme.officialPortalURL.replacingOccurrences(of: "https://", with: ""))")
                                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                                }
                                .foregroundColor(accentColor)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(accentColor.opacity(0.12)))
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 24)
                    }
                }
            }
            .navigationTitle(scheme.acronym)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(accentColor)
                }
            }
        }
    }
}
