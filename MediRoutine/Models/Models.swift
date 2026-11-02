import Foundation
import SwiftUI

// MARK: - App Language (Indian Regional Languages)
enum AppLanguage: String, CaseIterable, Codable, Identifiable {
    case english = "English"
    case hindi = "हिन्दी (Hindi)"
    case tamil = "தமிழ் (Tamil)"
    case telugu = "తెలుగు (Telugu)"
    case bengali = "বাংলা (Bengali)"
    case marathi = "मराठी (Marathi)"
    case gujarati = "ગુજરાતી (Gujarati)"
    case kannada = "ಕನ್ನಡ (Kannada)"
    case malayalam = "മലയാളം (Malayalam)"
    case punjabi = "ਪੰਜਾਬੀ (Punjabi)"
    
    var id: String { rawValue }
    
    var code: String {
        switch self {
        case .english: return "en-IN"
        case .hindi: return "hi-IN"
        case .tamil: return "ta-IN"
        case .telugu: return "te-IN"
        case .bengali: return "bn-IN"
        case .marathi: return "mr-IN"
        case .gujarati: return "gu-IN"
        case .kannada: return "kn-IN"
        case .malayalam: return "ml-IN"
        case .punjabi: return "pa-IN"
        }
    }
    
    var shortLabel: String {
        switch self {
        case .english: return "EN"
        case .hindi: return "हिं"
        case .tamil: return "தமி"
        case .telugu: return "తెలు"
        case .bengali: return "বাং"
        case .marathi: return "मरा"
        case .gujarati: return "ગુજ"
        case .kannada: return "ಕನ್ನ"
        case .malayalam: return "മല"
        case .punjabi: return "ਪੰ"
        }
    }
}

// MARK: - Medicine Form
enum MedicineForm: String, CaseIterable, Codable {
    case tablet = "tablet"
    case capsule = "capsule"
    case syrup = "syrup"
    case injection = "injection"
    case drops = "drops"
    case inhaler = "inhaler"
    
    var iconName: String {
        switch self {
        case .tablet: return "pills.fill"
        case .capsule: return "capsule.fill"
        case .syrup: return "cross.vial.fill"
        case .injection: return "syringe.fill"
        case .drops: return "drop.fill"
        case .inhaler: return "wind"
        }
    }
}

// MARK: - Meal Timing / Frequency
enum MealTiming: String, CaseIterable, Codable {
    case afterFood = "After food"
    case beforeFood = "Before food"
    case withFood = "With food"
    case emptyStomach = "Empty stomach"
    case beforeSleep = "Before sleep"
    case anytime = "Anytime"
}

// MARK: - Medicine Model
struct Medicine: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var dosage: String               // e.g. "500 mg", "1000 IU", "10 mg"
    var form: MedicineForm = .tablet
    var quantityPerDose: Int = 1      // e.g. 1 tablet, 1 capsule
    var timing: MealTiming = .afterFood
    var assignedMemberId: UUID?       // Which family member this belongs to
    var assignedMemberName: String = "Ayush"
    var stockCount: Int = 30         // Remaining pills
    var refillThreshold: Int = 5     // Alert when stock is low
    var notes: String = ""
    var colorHex: String = "E53950"  // Primary accent
    var expiryDate: Date = Calendar.current.date(byAdding: .month, value: 6, to: Date()) ?? Date()
    var batchNumber: String = "MR-8204"
    var instructions: String = "Take with a glass of water after meals"
    
    var doseDescription: String {
        "\(quantityPerDose) \(form.rawValue) • \(timing.rawValue)"
    }
    
    var isLowStock: Bool {
        stockCount <= refillThreshold
    }
    
    var daysUntilExpiry: Int {
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: Date())
        let startOfExpiry = calendar.startOfDay(for: expiryDate)
        let components = calendar.dateComponents([.day], from: startOfToday, to: startOfExpiry)
        return components.day ?? 0
    }
    
    var isExpired: Bool {
        daysUntilExpiry <= 0
    }
    
    var isExpiringSoon: Bool {
        daysUntilExpiry > 0 && daysUntilExpiry <= 30
    }
    
    var expiryStatusString: String {
        if isExpired {
            return "Expired \(abs(daysUntilExpiry)) days ago"
        } else if daysUntilExpiry <= 7 {
            return "Expires in \(daysUntilExpiry) days!"
        } else if daysUntilExpiry <= 30 {
            return "Expires in \(daysUntilExpiry) days"
        } else {
            let formatter = DateFormatter()
            formatter.dateFormat = "MMM yyyy"
            return "Exp: \(formatter.string(from: expiryDate))"
        }
    }
}

// MARK: - Dose Reminder
struct ScheduledDose: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var medicineId: UUID
    var medicineName: String
    var doseDescription: String
    var scheduledTime: Date          // Date component representing time of day
    var isTaken: Bool = false
    var takenAt: Date? = nil
    var assignedMemberName: String = "Ayush"
    var assignedMemberId: UUID? = nil
    
    func quantityPerDose(fallback: Int = 1) -> Int {
        let components = doseDescription.split(separator: " ")
        if let first = components.first, let qty = Int(first) {
            return qty
        }
        return fallback
    }
    
    var timeString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "hh:mm a"
        return formatter.string(from: scheduledTime)
    }
}

// MARK: - App Notification Model
enum NotificationType: String, Codable {
    case lowStock = "Low Stock Alert"
    case expiryAlert = "Medicine Expiry"
    case doseReminder = "Dose Reminder"
    case doctorAppointment = "Doctor Appointment"
    case healthAlert = "Clinical Insight"
    
    var iconName: String {
        switch self {
        case .lowStock: return "exclamationmark.triangle.fill"
        case .expiryAlert: return "hourglass.bottomhalf.filled"
        case .doseReminder: return "bell.badge.fill"
        case .doctorAppointment: return "stethoscope"
        case .healthAlert: return "waveform.path.ecg"
        }
    }
    
    var iconColorHex: String {
        switch self {
        case .lowStock: return "F59E0B"
        case .expiryAlert: return "EF4444"
        case .doseReminder: return "3B82F6"
        case .doctorAppointment: return "10B981"
        case .healthAlert: return "8B5CF6"
        }
    }
}

struct AppNotification: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var message: String
    var type: NotificationType
    var timestamp: Date = Date()
    var isRead: Bool = false
    var relatedMedicineId: UUID? = nil
    var relatedDoctorId: UUID? = nil
    var actionTitle: String? = nil
    
    var timeAgoString: String {
        let diff = Int(Date().timeIntervalSince(timestamp))
        if diff < 60 { return "Just now" }
        if diff < 3600 { return "\(diff / 60)m ago" }
        if diff < 86400 { return "\(diff / 3600)h ago" }
        return "\(diff / 86400)d ago"
    }
}

// MARK: - Doctor Directory & Appointment Booking
struct Doctor: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var specialty: String
    var hospital: String
    var experienceYears: Int
    var rating: Double
    var consultationFee: String
    var degrees: String
    var avatarSystemName: String = "person.text.rectangle.fill"
    var availableSlots: [String] = ["09:30 AM", "11:00 AM", "02:30 PM", "04:45 PM", "06:15 PM"]
    var filledSlots: [String] = ["10:15 AM", "01:00 PM", "03:30 PM"]
    var surgerySlots: [String] = ["11:45 AM", "02:00 PM"]
    var breakSlots: [String] = ["01:30 PM"]
    var waitingQueueCount: Int = 3
    var avgWaitMinutes: Int = 12
    var roomNumber: String = "Room 204"
    var isEmergencyAvailable: Bool = true
    var about: String = "Specialist in comprehensive diagnostic and preventive therapeutic medicine."
}

// MARK: - Government Health Schemes Model
struct GovtHealthScheme: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var acronym: String
    var ministry: String
    var coverageAmount: String
    var category: String // "Insurance", "Generic Meds", "Maternal/Child", "Elderly", "Digital Health"
    var summary: String
    var fullDescription: String
    var keyBenefits: [String]
    var eligibilityChecklist: [String]
    var documentsRequired: [String]
    var stepsToAvail: [SchemeStep]
    var tollFreeHelpline: String
    var officialPortalURL: String
    var badgeColorHex: String
    var iconName: String
}

struct SchemeStep: Identifiable, Codable, Hashable {
    var id: Int
    var title: String
    var detail: String
    var tip: String?
}

enum AppointmentStatus: String, Codable {
    case confirmed = "Confirmed"
    case scheduled = "Scheduled"
    case completed = "Completed"
    case cancelled = "Cancelled"
}

struct DoctorAppointment: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var doctor: Doctor
    var patientName: String
    var appointmentDate: Date
    var timeSlot: String
    var tokenNumber: String
    var status: AppointmentStatus = .confirmed
    var reasonForVisit: String = "Routine Health Consultation"
    var isVirtual: Bool = false
    var clinicAddress: String = "Fortis Memorial Research Institute, Gurugram"
    
    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE, MMM d, yyyy"
        return formatter.string(from: appointmentDate)
    }
}

// MARK: - Medical Documents & History Vault
enum DocumentCategory: String, CaseIterable, Codable {
    case prescription = "Prescriptions"
    case labReport = "Lab Reports"
    case diagnosticScan = "Scans & Imaging"
    case dischargeSummary = "Discharge Summaries"
    case vaccineCertificate = "Vaccines"
    
    var iconName: String {
        switch self {
        case .prescription: return "doc.text.fill"
        case .labReport: return "cross.vial.fill"
        case .diagnosticScan: return "waveform.path.ecg.rectangle.fill"
        case .dischargeSummary: return "newspaper.fill"
        case .vaccineCertificate: return "checkmark.seal.fill"
        }
    }
}

struct MedicalDocument: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var category: DocumentCategory
    var doctorOrLabName: String
    var date: Date = Date()
    var summary: String
    var patientName: String = "Ayush"
    var tags: [String] = []
    var isFlaggedForDoctorShift: Bool = true
    var keyMetrics: [String: String] = [:] // e.g. ["HbA1c": "6.2%", "Fasting Blood Sugar": "98 mg/dL"]
    var rawClinicalReportText: String = ""
    var fileName: String? = nil
    var fileSizeString: String = "1.4 MB"
    
    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd MMM yyyy"
        return formatter.string(from: date)
    }
}

// MARK: - AI Prescription Scanner Models
struct ScannedMedicineItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var dosage: String
    var form: MedicineForm = .tablet
    var timing: MealTiming = .afterFood
    var frequency: String = "1-0-1 (Twice daily)"
    var duration: String = "5 Days"
    var confidenceScore: Double = 0.96
    var notes: String = ""
    var isSelectedForImport: Bool = true
    var doseHours: [Int] = []          // 24h clock hours to schedule reminders; empty = legacy single staggered dose
    var isAsNeeded: Bool = false       // SOS medicines are stocked but never scheduled
}

struct ScannedPrescription: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var doctorName: String
    var clinicOrHospital: String
    var dateScanned: Date = Date()
    var diagnosis: String
    var patientName: String
    var overallConfidence: Double
    var medicines: [ScannedMedicineItem]
    var rawRecognizedText: String
    var instructionsSummary: String
    var vitalsSummary: String = "BP 138/88 • HR 74 • SpO2 98%"
    var codesSummary: String = "I10 & J20.9"
    var safetyTitle: String = "0 DRUG-DRUG INTERACTIONS DETECTED"
    var safetyDetail: String = "All active chemical salts cross-checked against Indian Pharmacopoeia & US FDA standards. Concurrent dosage verified safe."
}

// MARK: - Vital Types
enum VitalType: String, CaseIterable, Codable {
    case heartRate = "Heart Rate"
    case bloodPressure = "Blood Pressure"
    case bloodSugar = "Blood Sugar"
    case temperature = "Temperature"
    case steps = "Steps"
    case sleep = "Sleep"
    case weight = "Weight"
    
    var iconName: String {
        switch self {
        case .heartRate: return "heart.fill"
        case .bloodPressure: return "gauge.with.needle.fill"
        case .bloodSugar: return "drop.fill"
        case .temperature: return "thermometer.medium"
        case .steps: return "figure.walk"
        case .sleep: return "moon.zzz.fill"
        case .weight: return "scalemass.fill"
        }
    }
    
    var unit: String {
        switch self {
        case .heartRate: return "bpm"
        case .bloodPressure: return "mmHg"
        case .bloodSugar: return "mg/dL"
        case .temperature: return "°C"
        case .steps: return "steps"
        case .sleep: return "hrs"
        case .weight: return "kg"
        }
    }
    
    var color: Color {
        switch self {
        case .heartRate: return Color(red: 0.98, green: 0.22, blue: 0.38)
        case .bloodPressure: return Color(red: 0.88, green: 0.18, blue: 0.42)
        case .bloodSugar: return Color(red: 0.05, green: 0.65, blue: 0.98)
        case .temperature: return Color(red: 0.08, green: 0.82, blue: 0.48)
        case .steps: return Color(red: 0.98, green: 0.58, blue: 0.12)
        case .sleep: return Color(red: 0.62, green: 0.38, blue: 0.98)
        case .weight: return Color(red: 0.05, green: 0.78, blue: 0.88)
        }
    }
}

// MARK: - Vital Record
struct VitalRecord: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var type: VitalType
    var value: Double
    var secondaryValue: Double? = nil // For BP diastolic (e.g. 118 / 76)
    var date: Date = Date()
    var status: String = "Normal"     // "Normal", "Elevated", "Low", "Optimal"
    var notes: String = ""
    
    var displayValue: String {
        switch type {
        case .bloodPressure:
            if let sec = secondaryValue {
                return "\(Int(value))/\(Int(sec))"
            }
            return "\(Int(value))"
        case .temperature:
            return String(format: "%.1f", value)
        case .heartRate, .steps:
            return "\(Int(value))"
        case .bloodSugar, .weight:
            return String(format: "%.0f", value)
        case .sleep:
            return String(format: "%.1f", value)
        }
    }
    
    static func calculateStatus(type: VitalType, value: Double, secondary: Double? = nil) -> String {
        switch type {
        case .heartRate:
            if value < 60 { return "Low" }
            if value <= 100 { return "Normal" }
            return "Elevated"
        case .bloodPressure:
            let sys = value
            let dia = secondary ?? 80
            if sys < 120 && dia < 80 { return "Optimal" }
            if sys <= 129 && dia < 80 { return "Elevated" }
            return "High"
        case .bloodSugar:
            if value < 70 { return "Low" }
            if value <= 110 { return "Normal" }
            if value <= 140 { return "Borderline" }
            return "High"
        case .temperature:
            if value < 36.0 { return "Low" }
            if value <= 37.3 { return "Normal" }
            return "Fever"
        case .steps:
            return value >= 8000 ? "Goal Met" : "Active"
        case .sleep:
            return value >= 7.0 ? "Restful" : "Short"
        case .weight:
            return "Logged"
        }
    }
}

// MARK: - Family Member
struct FamilyMember: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var relation: String             // "Father", "Mother", "You", "Brother"
    var age: Int
    var primaryCondition: String     // "Diabetes", "BP", "General", "Allergy"
    var avatarSystemName: String = "person.crop.circle.fill"
    var avatarColorHex: String = "E53950"
    var notes: String = ""
    var medicationsCount: Int = 1
    var phoneNumber: String = "+91 98765 43210"
    var vitals: [VitalRecord] = []
    
    var subtitle: String {
        "Age \(age) • \(primaryCondition)"
    }
    
    var displayNameWithRelation: String {
        "\(name) (\(relation))"
    }
}

// MARK: - Emergency Contact
struct EmergencyContact: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var relationship: String
    var phone: String
    var isPrimary: Bool = false
}

// MARK: - Day Dose Stat (for reports)
struct DayDoseStat: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var dayShort: String   // "Mon", "Tue", etc.
    var takenCount: Int
    var totalCount: Int
    
    var adherencePercentage: Double {
        guard totalCount > 0 else { return 100 }
        return (Double(takenCount) / Double(totalCount)) * 100
    }
}

// MARK: - Health Insurance Policy Model
struct HealthInsurancePolicy: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var insurerName: String          // e.g. "Star Health & Allied Insurance", "HDFC ERGO", "Niva Bupa"
    var policyNumber: String         // e.g. "POL-2026-98124501"
    var planName: String             // e.g. "Family Health Optima Comprehensive"
    var policyHolderName: String     // e.g. "Ayush Sharma"
    var sumInsured: String           // e.g. "₹15,00,000"
    var remainingBalance: String     // e.g. "₹14,20,000"
    var validFrom: Date = Date().addingTimeInterval(-86400 * 90)
    var validTill: Date = Date().addingTimeInterval(86400 * 275)
    var tpaName: String              // Third Party Administrator e.g. "Medi Assist TPA"
    var tpaIdNumber: String          // e.g. "MA-77401928"
    var cashlessHelpline: String     // e.g. "1800 425 2255"
    var networkHospitalsCount: Int = 14200
    var coveredMembers: [String] = ["Ayush (Self)", "Rohan (Father)", "Sunita (Mother)"]
    var roomRentLimit: String        // e.g. "Single Private A/C Room (No Cap)"
    var preHospitalizationDays: Int = 60
    var postHospitalizationDays: Int = 90
    var copayPercentage: String      // e.g. "0% (Zero Copay)"
    var cardColorHex: String = "0284C7" // Deep Sky Cyan / Blue
    var isEmergencyCashlessActive: Bool = true
    
    var validTillFormatted: String {
        let fmt = DateFormatter()
        fmt.dateFormat = "dd MMM yyyy"
        return fmt.string(from: validTill)
    }
    
    var daysLeft: Int {
        let diff = Calendar.current.dateComponents([.day], from: Date(), to: validTill).day ?? 0
        return max(diff, 0)
    }
}

// MARK: - Medicine Price Comparison & Savings Model
struct MedicinePriceComparison: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var brandedName: String          // e.g. "Crocin 650 Advance" / "Glycomet-GP 2"
    var genericName: String          // e.g. "Paracetamol 650mg" / "Metformin + Glimepiride"
    var manufacturer: String         // e.g. "GSK Pharmaceuticals"
    var brandedPrice: Double         // e.g. ₹32.00
    var genericPrice: Double         // e.g. ₹6.50
    var packageSize: String          // "Strip of 15 Tablets"
    var dosageForm: String           // "Tablet", "Capsule", "Syrup"
    var janAushadhiAvailable: Bool   // true
    var savingsTip: String           // "Saves ₹25.50 per strip with exact same chemical bio-equivalence"
    
    var savingsAmount: Double {
        max(brandedPrice - genericPrice, 0)
    }
    
    var savingsPercentage: Int {
        guard brandedPrice > 0 else { return 0 }
        return Int(((brandedPrice - genericPrice) / brandedPrice) * 100)
    }
}

// MARK: - Clinical Diet & Nutrition Plan Model
struct DietMealPlan: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var mealTime: String             // "Breakfast", "Lunch", "Evening Snack", "Dinner"
    var optimalTime: String          // "08:30 AM", "01:15 PM", "05:00 PM", "08:00 PM"
    var title: String                // "Heart & Sugar Guard Oats Bowl"
    var calories: Int                // 340 kcal
    var glycemicIndex: String        // "Low GI (35)"
    var recommendedFoods: [String]   // ["Rolled oats with chia seeds", "Boiled egg white / Almond milk", "Cinnamon powder"]
    var medicinesToTakeWith: [String] // ["Metformin 500 mg (After meal)", "Multivitamin"]
    var foodsToAvoid: [String]       // ["White sugar", "Sweetened fruit juices", "Deep-fried snacks"]
    var hydrationTargetML: Int       // 500 ml
    var clinicalBenefit: String      // "Maintains post-prandial glycemic curve and enhances Metformin tolerance"
    var iconName: String             // "cup.and.saucer.fill"
    var accentColorHex: String       // "10B981"
}

// MARK: - Voice Health Assistant Query & Response Model
struct VoiceHealthInteraction: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var userQuestion: String
    var spokenAnswer: String
    var timestamp: Date = Date()
    var category: String             // "Medication Interaction", "Missed Dose", "Diet", "Side Effects"
    var isEmergencyWarning: Bool = false
    var actionSuggestion: String? = nil
}

// MARK: - Smart Wristband / Wearable Device Model
struct SmartWristbandDevice: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var brand: String
    var model: String
    var isConnected: Bool
    var batteryLevel: Int             // 0 - 100%
    var rssi: Int                     // Signal dBm e.g. -58
    var firmwareVersion: String
    var lastSyncDate: Date
    var isVibrateOnMedicineEnabled: Bool
    var isContinuousTelemetryEnabled: Bool
    var isFallDetectionEnabled: Bool
    var liveHeartRate: Double         // BPM
    var liveSpO2: Double              // %
    var liveTemperature: Double       // Celsius
    var dailySteps: Int
    var activeCalories: Int           // kcal
    var sleepHours: Double            // hrs
    
    var isAppleWatch: Bool {
        brand.localizedCaseInsensitiveContains("Apple") || name.localizedCaseInsensitiveContains("Apple Watch")
    }
}


