import SwiftUI

struct DietPlanView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var store: DataStore
    @Environment(\.colorScheme) var colorScheme
    
    @State private var loggedWaterML: Int = 1250
    @State private var totalWaterTargetML: Int = 2500
    @State private var selectedDietCondition: Int = 0 // 0: Diabetic & Heart, 1: Low Sodium BP, 2: Digestive & GERD
    
    var body: some View {
        NavigationView {
            ZStack {
                (colorScheme == .dark ? AppTheme.screenBackgroundDark : Color(red: 245/255, green: 247/255, blue: 252/255))
                    .ignoresSafeArea()
                
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 20) {
                        // MARK: - Condition Category Selector
                        Picker("Diet Condition", selection: $selectedDietCondition) {
                            Text("Diabetes & Cardiac").tag(0)
                            Text("Low-Sodium BP").tag(1)
                            Text("Digestive & GERD").tag(2)
                        }
                        .pickerStyle(SegmentedPickerStyle())
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        
                        // MARK: - Water Hydration Tracker Banner
                        VStack(spacing: 10) {
                            HStack {
                                HStack(spacing: 8) {
                                    ZStack {
                                        Circle()
                                            .fill(AppTheme.cyberCyan.opacity(0.18))
                                            .frame(width: 36, height: 36)
                                        Image(systemName: "drop.fill")
                                            .font(.system(size: 16))
                                            .foregroundColor(AppTheme.cyberCyan)
                                    }
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("DAILY HYDRATION TRACKER")
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                            .foregroundColor(AppTheme.cyberCyan)
                                        Text("\(loggedWaterML) / \(totalWaterTargetML) mL")
                                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                                            .foregroundColor(.primary)
                                    }
                                }
                                
                                Spacer()
                                
                                Button(action: {
                                    HapticManager.shared.impact(style: .medium)
                                    loggedWaterML = min(loggedWaterML + 250, 4000)
                                }) {
                                    HStack(spacing: 4) {
                                        Image(systemName: "plus")
                                            .font(.system(size: 11, weight: .bold))
                                        Text("250 mL")
                                            .font(.system(size: 12, weight: .bold, design: .rounded))
                                    }
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(Capsule().fill(AppTheme.cyberCyan))
                                }
                            }
                            
                            // Progress Bar
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Color.secondary.opacity(0.15))
                                        .frame(height: 6)
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [AppTheme.cyberCyan, AppTheme.infoBlue],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: min(CGFloat(loggedWaterML) / CGFloat(totalWaterTargetML) * geo.size.width, geo.size.width), height: 6)
                                }
                            }
                            .frame(height: 6)
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 16, accentColor: AppTheme.cyberCyan.opacity(0.3), elevation: 2)
                        .padding(.horizontal, 16)
                        
                        // MARK: - Macronutrient Target Distribution
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("CLINICAL MACRONUTRIENT TARGETS")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(.secondary)
                                Spacer()
                                Text("1,850 kcal / day")
                                    .font(.system(size: 12, weight: .heavy, design: .monospaced))
                                    .foregroundColor(AppTheme.alertOrange)
                            }
                            
                            HStack(spacing: 8) {
                                MacroPill(title: "Carbs", value: "210g", percentage: "45%", color: Color.orange)
                                MacroPill(title: "Protein", value: "85g", percentage: "25%", color: AppTheme.neonGreen)
                                MacroPill(title: "Fats", value: "45g", percentage: "20%", color: AppTheme.cyberCyan)
                                MacroPill(title: "Fiber", value: "38g", percentage: "High", color: Color.purple)
                            }
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 16, accentColor: AppTheme.alertOrange.opacity(0.3), elevation: 2)
                        .padding(.horizontal, 16)
                        
                        // MARK: - Condition-Specific Clinical Nutrition Deep Dive
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 6) {
                                Image(systemName: "cross.case.fill")
                                    .foregroundColor(AppTheme.cyberCyan)
                                Text(selectedDietCondition == 0 ? "Diabetes & Cardiac Nutrition Protocol" : (selectedDietCondition == 1 ? "DASH Diet & Sodium Restriction Protocol" : "GERD & Upper GI Acid Reduction Protocol"))
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                            }
                            
                            VStack(alignment: .leading, spacing: 8) {
                                if selectedDietCondition == 0 {
                                    Text("• Glycemic Load Minimization: Replace refined white rice and maida with complex carbohydrates like millets (Ragi, Jowar), steel-cut oats, and quinoa to avoid post-prandial glycemic spikes exceeding 140 mg/dL.")
                                    Text("• Cardiovascular Lipid Protection: Incorporate soluble viscous fiber (fenugreek seeds, isabgol psyllium husk) to lower ApoB and circulating LDL cholesterol.")
                                    Text("• Metformin Micronutrient Balance: Long-term biguanide therapy reduces intestinal absorption of Vitamin B12. Include curd, fortified nutritional yeast, or routine B12 methylcobalamin supplementation.")
                                } else if selectedDietCondition == 1 {
                                    Text("• Strict Sodium Ceiling: Cap total dietary sodium at 1,500 mg daily (approx. 2/3 teaspoon of table salt). Avoid canned broths, processed cheeses, papads, and soy sauce.")
                                    Text("• High Potassium Counterbalance: Ensure dietary potassium intake of 3,500–4,700 mg/day from spinach, pomegranate, and lentils to facilitate renal sodium excretion.")
                                    Text("• Antihypertensive Interaction: If taking ARBs (Telmisartan) or ACE inhibitors, refrain from commercial salt substitutes formulated with potassium chloride to prevent hyperkalemia.")
                                } else {
                                    Text("• Gastric Reflux Suppression: Avoid high-fat fried foods, citrus fruits, tomatoes, mint, chocolate, and caffeine which reduce lower esophageal sphincter (LES) basal resting pressure.")
                                    Text("• Chronobiological Meal Timing: Finish the final evening meal at least 3.5 hours prior to sleep. Elevate the head of the bed 15 cm.")
                                    Text("• PPI & Micronutrient Monitoring: Prolonged use of pantoprazole suppresses gastric acid required for ionizing elemental iron, magnesium, and calcium.")
                                }
                            }
                            .font(.system(size: 11, design: .rounded))
                            .foregroundColor(.secondary)
                            .lineSpacing(3)
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 16, accentColor: AppTheme.cyberCyan.opacity(0.3), elevation: 2)
                        .padding(.horizontal, 16)
                        
                        // MARK: - Meal Plan Timeline
                        VStack(alignment: .leading, spacing: 14) {
                            Text("TODAY'S CLINICAL MEAL SCHEDULE")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 18)
                            
                            ForEach(store.dietMealPlans) { meal in
                                MealCardView(meal: meal)
                                    .padding(.horizontal, 16)
                            }
                        }
                        
                        // MARK: - General Nutrition Advice Card
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 6) {
                                Image(systemName: "heart.text.square.fill")
                                    .foregroundColor(AppTheme.primaryRed)
                                Text("Medicine & Food Interaction Rules")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                            }
                            
                            VStack(alignment: .leading, spacing: 6) {
                                Text("• Never take Calcium supplements together with Thyroid medication (levothyroxine); space them 4 hours apart.")
                                Text("• Take Metformin with meals to minimize gastrointestinal discomfort and nausea.")
                                Text("• Avoid Grapefruit juice when taking statins (Atorvastatin) as it inhibits liver enzymes.")
                                Text("• Limit high-sodium pickles, processed meats, and namkeens to protect arterial elasticity.")
                            }
                            .font(.system(size: 11, design: .rounded))
                            .foregroundColor(.secondary)
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 16, accentColor: AppTheme.primaryRed.opacity(0.3), elevation: 2)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 24)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") { dismiss() }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(AppTheme.alertOrange)
                }
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 6) {
                        Image(systemName: "fork.knife")
                            .foregroundColor(AppTheme.alertOrange)
                        Text("Clinical Diet Plan")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                    }
                }
            }
        }
    }
}

// MARK: - Meal Card View
struct MealCardView: View {
    let meal: DietMealPlan
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header: Time, Name & Calories
            HStack(alignment: .top) {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(Color(hex: meal.accentColorHex).opacity(0.18))
                            .frame(width: 40, height: 40)
                        Image(systemName: meal.iconName)
                            .font(.system(size: 18))
                            .foregroundColor(Color(hex: meal.accentColorHex))
                    }
                    
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(meal.mealTime.uppercased())
                                .font(.system(size: 11, weight: .heavy, design: .monospaced))
                                .foregroundColor(Color(hex: meal.accentColorHex))
                            Text("• \(meal.optimalTime)")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundColor(.secondary)
                        }
                        
                        Text(meal.title)
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(.primary)
                    }
                }
                
                Spacer()
                
                // Calorie & GI Tag
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(meal.calories) kcal")
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .foregroundColor(.primary)
                    Text(meal.glycemicIndex)
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundColor(AppTheme.neonGreen)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(AppTheme.neonGreen.opacity(0.12)))
                }
            }
            
            Divider()
            
            // Recommended Foods
            VStack(alignment: .leading, spacing: 4) {
                Text("RECOMMENDED FOODS")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(.secondary)
                
                ForEach(meal.recommendedFoods, id: \.self) { food in
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundColor(AppTheme.neonGreen)
                            .padding(.top, 2)
                        Text(food)
                            .font(.system(size: 12, design: .rounded))
                            .foregroundColor(.primary)
                    }
                }
            }
            
            // Scheduled Medicines to Take With This Meal
            if !meal.medicinesToTakeWith.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "pill.fill")
                        .font(.system(size: 12))
                        .foregroundColor(AppTheme.primaryRed)
                        .padding(.top, 2)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text("PAIR WITH SCHEDULED MEDICINES:")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(AppTheme.primaryRed)
                        
                        ForEach(meal.medicinesToTakeWith, id: \.self) { med in
                            Text(med)
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundColor(.primary)
                        }
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10).fill(AppTheme.primaryRed.opacity(0.08)))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(AppTheme.primaryRed.opacity(0.2), lineWidth: 0.8))
            }
            
            // Clinical Benefit Explanation
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "cross.circle.fill")
                    .font(.system(size: 11))
                    .foregroundColor(Color(hex: meal.accentColorHex))
                    .padding(.top, 2)
                Text(meal.clinicalBenefit)
                    .font(.system(size: 11, design: .rounded))
                    .foregroundColor(.secondary)
            }
        }
        .padding(14)
        .liquidGlass(cornerRadius: 16, accentColor: Color(hex: meal.accentColorHex).opacity(0.3), elevation: 2)
    }
}

// MARK: - Macro Pill Component
struct MacroPill: View {
    let title: String
    let value: String
    let percentage: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 13, weight: .heavy, design: .monospaced))
                .foregroundColor(color)
            Text(percentage)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundColor(color.opacity(0.8))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(color.opacity(0.1))
        )
    }
}
