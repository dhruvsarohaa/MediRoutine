import SwiftUI

struct MedicineSavingsGuideView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var store: DataStore
    @Environment(\.colorScheme) var colorScheme
    
    @State private var searchText: String = ""
    @State private var selectedFilter: Int = 0 // 0: All, 1: Diabetes, 2: Cardiac/BP, 3: Gastric/General
    @State private var simulatedMonthlySpend: Double = 2500.0
    
    var filteredMeds: [MedicinePriceComparison] {
        store.medicineSavings.filter { item in
            if searchText.isEmpty { return true }
            return item.brandedName.localizedCaseInsensitiveContains(searchText) ||
                   item.genericName.localizedCaseInsensitiveContains(searchText) ||
                   item.manufacturer.localizedCaseInsensitiveContains(searchText)
        }
    }
    
    var totalEstimatedAnnualSavings: Double {
        let avgGenericSavingRatio = 0.80 // 80% average generic savings
        return (simulatedMonthlySpend * 12) * avgGenericSavingRatio
    }
    
    var body: some View {
        NavigationView {
            ZStack {
                (colorScheme == .dark ? AppTheme.screenBackgroundDark : Color(red: 245/255, green: 247/255, blue: 252/255))
                    .ignoresSafeArea()
                
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 20) {
                        // MARK: - Hero Savings Calculator Card
                        VStack(spacing: 12) {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("SMART PHARMACY SAVINGS")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(AppTheme.neonGreen)
                                    
                                    Text("Save Up to 85% on Meds")
                                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                                        .foregroundColor(.white)
                                }
                                
                                Spacer()
                                
                                ZStack {
                                    Circle()
                                        .fill(AppTheme.neonGreen.opacity(0.2))
                                        .frame(width: 44, height: 44)
                                    Image(systemName: "tag.fill")
                                        .font(.system(size: 20))
                                        .foregroundColor(AppTheme.neonGreen)
                                }
                            }
                            
                            Divider().background(Color.white.opacity(0.15))
                            
                            // Annual savings dynamic ticker
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("Your Estimated Annual Family Savings:")
                                        .font(.system(size: 12, weight: .medium, design: .rounded))
                                        .foregroundColor(.white.opacity(0.85))
                                    Spacer()
                                    Text("₹\(Int(totalEstimatedAnnualSavings)) / year")
                                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                                        .foregroundColor(AppTheme.neonGreen)
                                }
                                
                                // Interactive slider for monthly medicine spend
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text("Monthly Medicine Expenses:")
                                            .font(.system(size: 11, design: .rounded))
                                            .foregroundColor(.white.opacity(0.7))
                                        Spacer()
                                        Text("₹\(Int(simulatedMonthlySpend)) / mo")
                                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                                            .foregroundColor(.white)
                                    }
                                    
                                    Slider(value: $simulatedMonthlySpend, in: 500...10000, step: 250)
                                        .accentColor(AppTheme.neonGreen)
                                }
                            }
                        }
                        .padding(16)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: "064E3B"), Color(hex: "065F46"), Color.black],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .cornerRadius(20)
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .stroke(AppTheme.neonGreen.opacity(0.3), lineWidth: 1)
                        )
                        .shadow(color: AppTheme.neonGreen.opacity(0.2), radius: 8, x: 0, y: 4)
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        
                        // MARK: - Search Bar
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(.secondary)
                            TextField("Search branded medicine (e.g. Crocin, Glycomet, Telma)...", text: $searchText)
                                .font(.system(size: 13, design: .rounded))
                            if !searchText.isEmpty {
                                Button(action: { searchText = "" }) {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .liquidGlass(cornerRadius: 14, elevation: 2)
                        .padding(.horizontal, 16)
                        
                        // MARK: - How to Save Money While Buying Medicines (Clinical Guidelines)
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 6) {
                                Image(systemName: "lightbulb.fill")
                                    .foregroundColor(AppTheme.alertOrange)
                                Text("5 Golden Rules to Cut Medicine Bills")
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                            }
                            
                            VStack(spacing: 8) {
                                SavingsTipRow(
                                    number: "1",
                                    title: "Ask Doctor for Generic Salt Name",
                                    desc: "NMC guidelines mandate doctors to write generic names (e.g. Paracetamol instead of Crocin)."
                                )
                                SavingsTipRow(
                                    number: "2",
                                    title: "Visit PM Jan Aushadhi Kendra (PMBJP)",
                                    desc: "Govt generic pharmacy stores offer exact bio-equivalent medicines at 50%–88% discount."
                                )
                                SavingsTipRow(
                                    number: "3",
                                    title: "Check Jan Aushadhi Sugam App",
                                    desc: "Scan your prescription barcode or search generic salt to locate in-stock chemist nearby."
                                )
                                SavingsTipRow(
                                    number: "4",
                                    title: "Avoid Duplicate Multivitamin Bundles",
                                    desc: "Buy standalone single active salts rather than overpriced promotional multi-combos."
                                )
                                SavingsTipRow(
                                    number: "5",
                                    title: "Buy Chronic Medications in 90-Day Bulk",
                                    desc: "Purchasing quarterly supplies for Diabetes / BP unlocks additional 15% pharmacy rebates."
                                )
                            }
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 16, accentColor: AppTheme.alertOrange.opacity(0.3), elevation: 2)
                        .padding(.horizontal, 16)
                        
                        // MARK: - Branded vs Generic Price Comparison List
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("POPULAR MEDICINE PRICE COMPARISONS")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(.secondary)
                                Spacer()
                                Text("\(filteredMeds.count) Verified")
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                                    .foregroundColor(AppTheme.neonGreen)
                            }
                            .padding(.horizontal, 16)
                            
                            ForEach(filteredMeds) { item in
                                MedicinePriceCardView(item: item)
                                    .padding(.horizontal, 16)
                            }
                        }
                        .padding(.bottom, 24)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") { dismiss() }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(AppTheme.neonGreen)
                }
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 6) {
                        Image(systemName: "tag.fill")
                            .foregroundColor(AppTheme.neonGreen)
                        Text("Save Money on Meds")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                    }
                }
            }
        }
    }
}

// MARK: - Medicine Price Card View
struct MedicinePriceCardView: View {
    let item: MedicinePriceComparison
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header: Branded vs Generic
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.brandedName)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.primary)
                    
                    Text("Generic Salt: \(item.genericName)")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(AppTheme.cyberCyan)
                    
                    Text("Mfg: \(item.manufacturer) • \(item.packageSize)")
                        .font(.system(size: 10, design: .rounded))
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                // Savings Badge
                VStack(spacing: 2) {
                    Text("SAVE")
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text("\(item.savingsPercentage)%")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(AppTheme.neonGreen))
                .shadow(color: AppTheme.neonGreen.opacity(0.3), radius: 4, x: 0, y: 2)
            }
            
            Divider()
            
            // Comparison Grid
            HStack(spacing: 12) {
                // Branded price
                VStack(alignment: .leading, spacing: 2) {
                    Text("Branded Market Price")
                        .font(.system(size: 10, design: .rounded))
                        .foregroundColor(.secondary)
                    Text("₹\(String(format: "%.2f", item.brandedPrice))")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(AppTheme.primaryRed)
                }
                
                Image(systemName: "arrow.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.secondary)
                
                // Jan Aushadhi Generic Price
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text("Jan Aushadhi Generic")
                            .font(.system(size: 10, design: .rounded))
                            .foregroundColor(.secondary)
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 10))
                            .foregroundColor(AppTheme.neonGreen)
                    }
                    Text("₹\(String(format: "%.2f", item.genericPrice))")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundColor(AppTheme.neonGreen)
                }
                
                Spacer()
                
                // Net Pocket Savings
                VStack(alignment: .trailing, spacing: 2) {
                    Text("You Pocket")
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                        .foregroundColor(.secondary)
                    Text("+₹\(String(format: "%.2f", item.savingsAmount))")
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundColor(AppTheme.neonGreen)
                }
            }
            
            // Clinical Savings Tip
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "info.circle")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Text(item.savingsTip)
                    .font(.system(size: 11, design: .rounded))
                    .foregroundColor(.secondary)
            }
        }
        .padding(14)
        .liquidGlass(cornerRadius: 16, accentColor: AppTheme.neonGreen.opacity(0.35), elevation: 2)
    }
}

// MARK: - Tip Row
struct SavingsTipRow: View {
    let number: String
    let title: String
    let desc: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.system(size: 10, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .frame(width: 18, height: 18)
                .background(Circle().fill(AppTheme.alertOrange))
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(.primary)
                Text(desc)
                    .font(.system(size: 11, design: .rounded))
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
    }
}
