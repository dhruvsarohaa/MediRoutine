import Foundation
import SwiftUI
import Combine

class DataStore: ObservableObject {
    static var shared: DataStore? = nil
    
    @Published var selectedTab: Int = 0
    @Published var isDarkMode: Bool = false {
        didSet { savePreferences() }
    }
    @Published var currentLanguage: AppLanguage = .english {
        didSet { savePreferences() }
    }
    
    // User Profile
    @Published var userName: String = "Ayush" {
        didSet { savePreferences() }
    }
    @Published var userEmail: String = "ayush@mediroutine.com" {
        didSet { savePreferences() }
    }
    @Published var userBloodGroup: String = "O+" {
        didSet { savePreferences() }
    }
    @Published var userAllergies: String = "Penicillin, Peanuts, Dust" {
        didSet { savePreferences() }
    }
    @Published var emergencyNotes: String = "Asthmatic: carry inhaler during seasonal change" {
        didSet { savePreferences() }
    }
    
    // Core Data collections
    @Published var medicines: [Medicine] = [] {
        didSet { saveMedicines() }
    }
    @Published var todaySchedule: [ScheduledDose] = [] {
        didSet { saveSchedule() }
    }
    @Published var familyMembers: [FamilyMember] = [] {
        didSet { saveFamily() }
    }
    @Published var vitals: [VitalRecord] = [] {
        didSet { saveVitals() }
    }
    @Published var emergencyContacts: [EmergencyContact] = [] {
        didSet { saveContacts() }
    }
    @Published var adherenceStats: [DayDoseStat] = [] {
        didSet { saveStats() }
    }
    
    // High-Impact Hackathon Feature Collections
    @Published var notifications: [AppNotification] = [] {
        didSet { saveNotifications() }
    }
    @Published var doctors: [Doctor] = [] {
        didSet { saveDoctors() }
    }
    @Published var appointments: [DoctorAppointment] = [] {
        didSet { saveAppointments() }
    }
    @Published var medicalDocuments: [MedicalDocument] = [] {
        didSet { saveMedicalDocuments() }
    }
    @Published var govtSchemes: [GovtHealthScheme] = []
    @Published var insurancePolicies: [HealthInsurancePolicy] = [] {
        didSet { saveInsurance() }
    }
    @Published var medicineSavings: [MedicinePriceComparison] = []
    @Published var dietMealPlans: [DietMealPlan] = []
    @Published var voiceInteractions: [VoiceHealthInteraction] = []
    
    // UI Navigation & Interactive Sheets
    @Published var unreadNotificationsCount: Int = 3
    @Published var showingAddMedicineSheet: Bool = false
    @Published var showingSOSSheet: Bool = false
    @Published var showingLogVitalSheet: Bool = false
    @Published var showingAddMemberSheet: Bool = false
    @Published var showingPulseScanner: Bool = false
    @Published var showingPrescriptionScanner: Bool = false
    @Published var showingLanguageSheet: Bool = false
    @Published var showingNotificationCenter: Bool = false
    @Published var showingBookDoctorSheet: Bool = false
    @Published var showingVaultSheet: Bool = false
    @Published var showingGovtSchemesSheet: Bool = false
    @Published var showingInsuranceVaultSheet: Bool = false
    @Published var showingAddInsuranceSheet: Bool = false
    @Published var showingMedicineSavingsSheet: Bool = false
    @Published var showingDietPlanSheet: Bool = false
    @Published var showingVoiceAssistantSheet: Bool = false
    @Published var showingWristbandSheet: Bool = false
    @Published var isWristbandSyncing: Bool = false
    
    // Smart Wristband State (Default: Apple Watch as primary for iOS ecosystem reliability)
    @Published var connectedWristband: SmartWristbandDevice = SmartWristbandDevice(
        name: "Apple Watch Series 10",
        brand: "Apple",
        model: "watchOS 11 • WatchConnectivity",
        isConnected: true,
        batteryLevel: 92,
        rssi: -48,
        firmwareVersion: "watchOS 11.2",
        lastSyncDate: Date(),
        isVibrateOnMedicineEnabled: true,
        isContinuousTelemetryEnabled: true,
        isFallDetectionEnabled: true,
        liveHeartRate: 72,
        liveSpO2: 98.6,
        liveTemperature: 36.6,
        dailySteps: 8420,
        activeCalories: 440,
        sleepHours: 7.5
    )
    @Published var availableWristbands: [SmartWristbandDevice] = [
        SmartWristbandDevice(name: "Apple Watch Ultra 2", brand: "Apple", model: "watchOS 11 • Cellular", isConnected: false, batteryLevel: 82, rssi: -54, firmwareVersion: "watchOS 11.2", lastSyncDate: Date().addingTimeInterval(-1800), isVibrateOnMedicineEnabled: true, isContinuousTelemetryEnabled: true, isFallDetectionEnabled: true, liveHeartRate: 75, liveSpO2: 99.0, liveTemperature: 36.5, dailySteps: 9820, activeCalories: 520, sleepHours: 7.8),
        SmartWristbandDevice(name: "MediBand Pro X1", brand: "MediRoutine Optical", model: "Bio-Sense BLE 5.3", isConnected: false, batteryLevel: 88, rssi: -58, firmwareVersion: "v3.4.1-PRO", lastSyncDate: Date().addingTimeInterval(-3600), isVibrateOnMedicineEnabled: true, isContinuousTelemetryEnabled: true, isFallDetectionEnabled: true, liveHeartRate: 74, liveSpO2: 98.4, liveTemperature: 36.6, dailySteps: 8240, activeCalories: 430, sleepHours: 7.4),
        SmartWristbandDevice(name: "Noise ColorFit Pro 5", brand: "Noise", model: "Pulse PPG", isConnected: false, batteryLevel: 94, rssi: -70, firmwareVersion: "v2.1.0", lastSyncDate: Date().addingTimeInterval(-7200), isVibrateOnMedicineEnabled: true, isContinuousTelemetryEnabled: false, isFallDetectionEnabled: false, liveHeartRate: 72, liveSpO2: 97.8, liveTemperature: 36.4, dailySteps: 6120, activeCalories: 320, sleepHours: 6.8),
        SmartWristbandDevice(name: "Boat Wave Sigma 3", brand: "Boat", model: "BioSensor", isConnected: false, batteryLevel: 65, rssi: -75, firmwareVersion: "v1.8.4", lastSyncDate: Date().addingTimeInterval(-14400), isVibrateOnMedicineEnabled: true, isContinuousTelemetryEnabled: false, isFallDetectionEnabled: false, liveHeartRate: 75, liveSpO2: 98.2, liveTemperature: 36.7, dailySteps: 5430, activeCalories: 280, sleepHours: 7.0)
    ]
    
    @Published var scheduleSearchText: String = ""
    @Published var scheduleFilterStatus: Int = 0 // 0: All, 1: Pending, 2: Taken
    
    private let defaults = UserDefaults.standard
    
    init() {
        DataStore.shared = self
        loadData()
        NotificationManager.shared.scheduleAllUpcomingDoses(schedule: todaySchedule, medicines: medicines)
        
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-dark") {
            isDarkMode = true
        }
        if args.contains("-sos") {
            showingSOSSheet = true
        }
        if args.contains("-addMed") {
            showingAddMedicineSheet = true
        }
        if let tabIdx = args.firstIndex(of: "-tab"), tabIdx + 1 < args.count, let t = Int(args[tabIdx + 1]) {
            selectedTab = t
        }
    }
    
    // MARK: - Notification Interactive Action Handling (Taken / Skipped)
    enum NotificationDoseAction {
        case taken
        case skipped
    }
    
    func handleNotificationDoseAction(doseIdString: String, action: NotificationDoseAction, medicineName: String) {
        let doseUUID = UUID(uuidString: doseIdString)
        let foundIndex = todaySchedule.firstIndex(where: { $0.id == doseUUID }) ?? todaySchedule.firstIndex(where: { !$0.isTaken })
        
        guard let index = foundIndex else { return }
        let dose = todaySchedule[index]
        
        switch action {
        case .taken:
            if !dose.isTaken {
                toggleDoseTaken(doseId: dose.id)
                
                let notif = AppNotification(
                    title: "Dose Taken: \(dose.medicineName)",
                    message: "Marked as taken via notification action. Current stock: \(medicines.first(where: { $0.id == dose.medicineId })?.stockCount ?? 0) pills.",
                    type: .doseReminder,
                    timestamp: Date(),
                    isRead: false,
                    relatedMedicineId: dose.medicineId
                )
                notifications.insert(notif, at: 0)
                unreadNotificationsCount += 1
                HapticManager.shared.notification(type: .success)
            }
        case .skipped:
            if dose.isTaken {
                toggleDoseTaken(doseId: dose.id)
            }
            updateAdherence()
            
            let notif = AppNotification(
                title: "Dose Skipped: \(dose.medicineName)",
                message: "Dose was skipped via notification action. Please resume scheduled timings for your next window.",
                type: .healthAlert,
                timestamp: Date(),
                isRead: false,
                relatedMedicineId: dose.medicineId
            )
            notifications.insert(notif, at: 0)
            unreadNotificationsCount += 1
            HapticManager.shared.notification(type: .warning)
        }
        
        saveSchedule()
        saveMedicines()
        NotificationManager.shared.scheduleAllUpcomingDoses(schedule: todaySchedule, medicines: medicines)
    }
    
    // MARK: - Localized String Helper (Delegates to LanguageManager)
    func tr(_ key: String) -> String {
        return LanguageManager.shared.translate(key, to: currentLanguage)
    }
    
    func greeting() -> String {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour < 12 {
            return tr("Good Morning")
        } else if hour < 17 {
            return tr("Good Afternoon")
        } else {
            return tr("Good Evening")
        }
    }
    
    func nextMedicine() -> ScheduledDose? {
        return todaySchedule.first(where: { !$0.isTaken }) ?? todaySchedule.first
    }
    
    // MARK: - Medication Actions
    func toggleDoseTaken(doseId: UUID) {
        if let index = todaySchedule.firstIndex(where: { $0.id == doseId }) {
            let wasTaken = todaySchedule[index].isTaken
            todaySchedule[index].isTaken.toggle()
            todaySchedule[index].takenAt = todaySchedule[index].isTaken ? Date() : nil
            
            // Adjust stock of related medicine in real time
            let medId = todaySchedule[index].medicineId
            if let medIdx = medicines.firstIndex(where: { $0.id == medId }) {
                if !wasTaken {
                    // Marked taken: consume stock
                    medicines[medIdx].stockCount = max(0, medicines[medIdx].stockCount - todaySchedule[index].quantityPerDose(fallback: 1))
                    if medicines[medIdx].isLowStock {
                        addLowStockNotification(for: medicines[medIdx])
                    }
                } else {
                    // Unmarked: restore stock
                    medicines[medIdx].stockCount += todaySchedule[index].quantityPerDose(fallback: 1)
                }
            }
            
            HapticManager.shared.notification(type: .success)
            updateAdherence()
        }
    }
    
    func markAllDosesTaken() {
        for index in todaySchedule.indices {
            if !todaySchedule[index].isTaken {
                todaySchedule[index].isTaken = true
                todaySchedule[index].takenAt = Date()
                let medId = todaySchedule[index].medicineId
                if let medIdx = medicines.firstIndex(where: { $0.id == medId }) {
                    medicines[medIdx].stockCount = max(0, medicines[medIdx].stockCount - 1)
                }
            }
        }
        HapticManager.shared.notification(type: .success)
        updateAdherence()
    }
    
    func refillMedicine(medicineId: UUID, amount: Int = 30) {
        if let index = medicines.firstIndex(where: { $0.id == medicineId }) {
            medicines[index].stockCount += amount
            // Extend expiry date forward by 6 months if expiring
            if medicines[index].isExpiringSoon || medicines[index].isExpired {
                medicines[index].expiryDate = Calendar.current.date(byAdding: .month, value: 6, to: Date()) ?? Date()
            }
            // Dismiss related low stock notification
            notifications.removeAll(where: { $0.relatedMedicineId == medicineId && $0.type == .lowStock })
            unreadNotificationsCount = notifications.filter({ !$0.isRead }).count
            HapticManager.shared.notification(type: .success)
        }
    }
    
    func deleteMedicine(id: UUID) {
        medicines.removeAll(where: { $0.id == id })
        todaySchedule.removeAll(where: { $0.medicineId == id })
        notifications.removeAll(where: { $0.relatedMedicineId == id })
        HapticManager.shared.impact(style: .medium)
        updateAdherence()
    }
    
    /// Adds a medicine with one scheduled dose and reminder per entry in `times`.
    /// An empty `times` stocks the medicine without scheduling anything (e.g. SOS medicines).
    func addScheduledMedicine(name: String, dosage: String, form: MedicineForm, quantity: Int, timing: MealTiming, times: [Date], memberName: String, notes: String = "") {
        let newMed = Medicine(
            name: name,
            dosage: dosage,
            form: form,
            quantityPerDose: quantity,
            timing: timing,
            assignedMemberName: memberName,
            stockCount: 30,
            refillThreshold: 5,
            notes: notes,
            expiryDate: Calendar.current.date(byAdding: .month, value: 12, to: Date()) ?? Date(),
            batchNumber: "MR-\(Int.random(in: 1000...9999))"
        )
        medicines.append(newMed)

        for time in times {
            let dose = ScheduledDose(
                medicineId: newMed.id,
                medicineName: "\(name) \(dosage)",
                doseDescription: "\(quantity) \(form.rawValue) • \(timing.rawValue)",
                scheduledTime: time,
                isTaken: false,
                assignedMemberName: memberName
            )
            todaySchedule.append(dose)
            NotificationManager.shared.scheduleDoseNotification(for: dose, medicine: newMed)
        }
        todaySchedule.sort(by: { $0.scheduledTime < $1.scheduledTime })

        if let memberIdx = familyMembers.firstIndex(where: { $0.name == memberName }) {
            familyMembers[memberIdx].medicationsCount += 1
        }

        HapticManager.shared.notification(type: .success)
        updateAdherence()
    }

    func addMedicine(name: String, dosage: String, form: MedicineForm, quantity: Int, timing: MealTiming, time: Date, memberName: String) {
        let newMed = Medicine(
            name: name,
            dosage: dosage,
            form: form,
            quantityPerDose: quantity,
            timing: timing,
            assignedMemberName: memberName,
            stockCount: 30,
            refillThreshold: 5,
            expiryDate: Calendar.current.date(byAdding: .month, value: 12, to: Date()) ?? Date(),
            batchNumber: "MR-\(Int.random(in: 1000...9999))"
        )
        medicines.append(newMed)
        
        let newDose = ScheduledDose(
            medicineId: newMed.id,
            medicineName: "\(name) \(dosage)",
            doseDescription: "\(quantity) \(form.rawValue) • \(timing.rawValue)",
            scheduledTime: time,
            isTaken: false,
            assignedMemberName: memberName
        )
        todaySchedule.append(newDose)
        todaySchedule.sort(by: { $0.scheduledTime < $1.scheduledTime })
        
        NotificationManager.shared.scheduleMedicineReminder(
            medicineName: "\(name) \(dosage)",
            doseInfo: "\(quantity) \(form.rawValue) • \(timing.rawValue)",
            time: time
        )
        
        // Update member medication count
        if let memberIdx = familyMembers.firstIndex(where: { $0.name == memberName }) {
            familyMembers[memberIdx].medicationsCount += 1
        }
        
        HapticManager.shared.notification(type: .success)
        updateAdherence()
    }
    
    private func addLowStockNotification(for medicine: Medicine) {
        if !notifications.contains(where: { $0.relatedMedicineId == medicine.id && $0.type == .lowStock }) {
            let notif = AppNotification(
                title: "Low Stock: \(medicine.name)",
                message: "Only \(medicine.stockCount) pills left! Tap 1-Tap Quick Refill to replenish stock.",
                type: .lowStock,
                relatedMedicineId: medicine.id
            )
            notifications.insert(notif, at: 0)
            unreadNotificationsCount += 1
        }
    }
    
    // MARK: - Vital Actions
    func addVital(type: VitalType, value: Double, secondary: Double? = nil, notes: String = "") {
        let calculatedStatus = VitalRecord.calculateStatus(type: type, value: value, secondary: secondary)
        let record = VitalRecord(
            type: type,
            value: value,
            secondaryValue: secondary,
            date: Date(),
            status: calculatedStatus,
            notes: notes
        )
        vitals.insert(record, at: 0)
        HapticManager.shared.impact(style: .medium)
    }
    
    // MARK: - Smart Wristband Methods
    func syncWristbandTelemetryNow() {
        isWristbandSyncing = true
        HapticManager.shared.impact(style: .medium)
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
            guard let self = self else { return }
            self.connectedWristband.lastSyncDate = Date()
            
            // Generate realistic telemetry jitter
            let newHR = Double.random(in: 72...76).rounded()
            let newSteps = self.connectedWristband.dailySteps + Int.random(in: 40...120)
            let newSpO2 = (Double.random(in: 98.0...99.0) * 10).rounded() / 10
            
            self.connectedWristband.liveHeartRate = newHR
            self.connectedWristband.dailySteps = newSteps
            self.connectedWristband.liveSpO2 = newSpO2
            
            // Feed into real vitals history
            self.addVital(type: .heartRate, value: newHR, notes: "Synced from \(self.connectedWristband.name)")
            self.addVital(type: .steps, value: Double(newSteps), notes: "Live pedometer sync")
            
            self.isWristbandSyncing = false
            HapticManager.shared.notification(type: .success)
        }
    }
    
    func connectDefaultWristband() {
        HapticManager.shared.impact(style: .rigid)
        connectedWristband.isConnected = true
        connectedWristband.lastSyncDate = Date()
        HapticManager.shared.notification(type: .success)
        syncWristbandTelemetryNow()
    }
    
    func connectWristband(device: SmartWristbandDevice) {
        HapticManager.shared.impact(style: .rigid)
        var old = connectedWristband
        old.isConnected = false
        if let idx = availableWristbands.firstIndex(where: { $0.id == device.id }) {
            var selected = availableWristbands[idx]
            selected.isConnected = true
            connectedWristband = selected
            availableWristbands.remove(at: idx)
            availableWristbands.insert(old, at: 0)
        }
        HapticManager.shared.notification(type: .success)
        syncWristbandTelemetryNow()
    }
    
    func disconnectWristband() {
        HapticManager.shared.impact(style: .medium)
        connectedWristband.isConnected = false
    }
    
    func latestVital(for type: VitalType) -> VitalRecord? {
        return vitals.first(where: { $0.type == type })
    }
    
    func vitalsHistory(for type: VitalType, limit: Int = 7) -> [VitalRecord] {
        return Array(vitals.filter { $0.type == type }.prefix(limit).reversed())
    }
    
    // MARK: - Family Member Actions
    func addFamilyMember(name: String, relation: String, age: Int, condition: String, phone: String = "+91 98765 43210") {
        let member = FamilyMember(
            name: name,
            relation: relation,
            age: age,
            primaryCondition: condition,
            notes: "Regular routine checkup",
            medicationsCount: 0,
            phoneNumber: phone
        )
        familyMembers.append(member)
        HapticManager.shared.notification(type: .success)
    }
    
    func updateFamilyMember(_ member: FamilyMember) {
        if let index = familyMembers.firstIndex(where: { $0.id == member.id }) {
            familyMembers[index] = member
            HapticManager.shared.notification(type: .success)
        }
    }
    
    func deleteFamilyMember(id: UUID) {
        familyMembers.removeAll(where: { $0.id == id })
        HapticManager.shared.impact(style: .medium)
    }
    
    // MARK: - Emergency Contact Actions
    func addEmergencyContact(name: String, relationship: String, phone: String) {
        let contact = EmergencyContact(name: name, relationship: relationship, phone: phone, isPrimary: emergencyContacts.isEmpty)
        emergencyContacts.append(contact)
        HapticManager.shared.notification(type: .success)
    }
    
    func deleteEmergencyContact(id: UUID) {
        emergencyContacts.removeAll(where: { $0.id == id })
        HapticManager.shared.impact(style: .medium)
    }
    
    // MARK: - Adherence & Reports Calculation
    func overallAdherencePercentage() -> Double {
        let totalTaken = adherenceStats.reduce(0) { $0 + $1.takenCount }
        let totalDoses = adherenceStats.reduce(0) { $0 + $1.totalCount }
        guard totalDoses > 0 else { return 100.0 }
        return (Double(totalTaken) / Double(totalDoses)) * 100.0
    }
    
    func totalDosesSummary() -> (taken: Int, total: Int) {
        let taken = adherenceStats.reduce(0) { $0 + $1.takenCount }
        let total = adherenceStats.reduce(0) { $0 + $1.totalCount }
        return (taken, total)
    }
    
    func updateAdherence() {
        let takenCount = todaySchedule.filter { $0.isTaken }.count
        let totalCount = todaySchedule.count
        
        let weekdayFormatter = DateFormatter()
        weekdayFormatter.dateFormat = "EEE"
        let currentDayShort = weekdayFormatter.string(from: Date())
        
        if let todayIndex = adherenceStats.firstIndex(where: { $0.dayShort == currentDayShort || $0.dayShort == "Today" }) {
            adherenceStats[todayIndex].takenCount = takenCount
            adherenceStats[todayIndex].totalCount = max(totalCount, 1)
        } else if let lastIndex = adherenceStats.indices.last {
            adherenceStats[lastIndex].takenCount = takenCount
            adherenceStats[lastIndex].totalCount = max(totalCount, 1)
        }
    }
    
    // MARK: - Doctor Shifting & Medical Dossier Generator
    func generateMedicalReportText() -> String {
        return generateDoctorShiftSummary()
    }
    
    func generateDoctorShiftSummary() -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .short
        
        var summary = """
        ==================================================
        🏥 MEDIROUTINE CLINICAL HEALTH & TRANSFER PASSPORT
        Generated: \(dateFormatter.string(from: Date()))
        Verification: Encrypted & Patient-Authorized
        ==================================================
        
        👤 PATIENT BIODATA
        • Name: \(userName)
        • Blood Group: \(userBloodGroup)
        • Email: \(userEmail)
        • Known Drug Allergies: \(userAllergies)
        • Chronic Conditions: Hypertension, Dust Allergy
        • Emergency Notes: \(emergencyNotes)
        
        --------------------------------------------------
        💊 CURRENT ACTIVE REGIMEN & PREVENTIVE DOSAGES
        """
        
        for med in medicines {
            summary += "\n• \(med.name) \(med.dosage) (\(med.form.rawValue.capitalized))\n  Directions: \(med.instructions) | Timing: \(med.timing.rawValue)\n  Batch: \(med.batchNumber) | \(med.expiryStatusString)"
        }
        
        summary += """
        \n
        --------------------------------------------------
        🩺 LATEST CLINICAL VITALS TELEMETRY
        """
        for type in VitalType.allCases {
            if let rec = latestVital(for: type) {
                summary += "\n• \(type.rawValue): \(rec.displayValue) \(type.unit) (\(rec.status))"
            }
        }
        
        summary += """
        \n
        --------------------------------------------------
        📑 VERIFIED MEDICAL VAULT RECORDS
        """
        for doc in medicalDocuments {
            summary += "\n• [\(doc.category.rawValue)] \(doc.title) (\(doc.formattedDate)) - \(doc.doctorOrLabName)\n  Summary: \(doc.summary)"
        }
        
        summary += """
        \n
        --------------------------------------------------
        🚨 EMERGENCY CONTACTS
        """
        for con in emergencyContacts {
            summary += "\n• \(con.name) (\(con.relationship)): \(con.phone)"
        }
        
        summary += "\n\n==================================================\nEnd of Clinical Transition Dossier • Verified by MediRoutine Biotech\n"
        return summary
    }
    
    // MARK: - Persistence (UserDefaults)
    private func savePreferences() {
        defaults.set(isDarkMode, forKey: "mr_isDarkMode")
        defaults.set(userName, forKey: "mr_userName")
        defaults.set(userEmail, forKey: "mr_userEmail")
        defaults.set(userBloodGroup, forKey: "mr_userBloodGroup")
        defaults.set(userAllergies, forKey: "mr_userAllergies")
        defaults.set(emergencyNotes, forKey: "mr_emergencyNotes")
        defaults.set(currentLanguage.rawValue, forKey: "mr_language")
    }
    
    private func saveMedicines() {
        if let data = try? JSONEncoder().encode(medicines) {
            defaults.set(data, forKey: "mr_medicines")
        }
    }
    
    private func saveSchedule() {
        if let data = try? JSONEncoder().encode(todaySchedule) {
            defaults.set(data, forKey: "mr_todaySchedule")
        }
    }
    
    private func saveFamily() {
        if let data = try? JSONEncoder().encode(familyMembers) {
            defaults.set(data, forKey: "mr_familyMembers")
        }
    }
    
    private func saveVitals() {
        if let data = try? JSONEncoder().encode(vitals) {
            defaults.set(data, forKey: "mr_vitals")
        }
    }
    
    private func saveContacts() {
        if let data = try? JSONEncoder().encode(emergencyContacts) {
            defaults.set(data, forKey: "mr_emergencyContacts")
        }
    }
    
    private func saveStats() {
        if let data = try? JSONEncoder().encode(adherenceStats) {
            defaults.set(data, forKey: "mr_adherenceStats")
        }
    }
    
    private func saveNotifications() {
        if let data = try? JSONEncoder().encode(notifications) {
            defaults.set(data, forKey: "mr_notifications")
        }
    }
    
    private func saveDoctors() {
        if let data = try? JSONEncoder().encode(doctors) {
            defaults.set(data, forKey: "mr_doctors")
        }
    }
    
    private func saveAppointments() {
        if let data = try? JSONEncoder().encode(appointments) {
            defaults.set(data, forKey: "mr_appointments")
        }
    }
    
    private func saveMedicalDocuments() {
        if let data = try? JSONEncoder().encode(medicalDocuments) {
            defaults.set(data, forKey: "mr_medicalDocuments")
        }
    }
    
    private func saveInsurance() {
        if let data = try? JSONEncoder().encode(insurancePolicies) {
            defaults.set(data, forKey: "mr_insurancePolicies")
        }
    }
    
    func loadData() {
        if defaults.object(forKey: "mr_isDarkMode") != nil {
            isDarkMode = defaults.bool(forKey: "mr_isDarkMode")
        }
        if let langStr = defaults.string(forKey: "mr_language"), let lang = AppLanguage(rawValue: langStr) {
            currentLanguage = lang
        }
        if let name = defaults.string(forKey: "mr_userName") { userName = name }
        if let email = defaults.string(forKey: "mr_userEmail") { userEmail = email }
        if let blood = defaults.string(forKey: "mr_userBloodGroup") { userBloodGroup = blood }
        if let all = defaults.string(forKey: "mr_userAllergies") { userAllergies = all }
        if let notes = defaults.string(forKey: "mr_emergencyNotes") { emergencyNotes = notes }
        
        var loadedMedicines = false
        if let medData = defaults.data(forKey: "mr_medicines"),
           let meds = try? JSONDecoder().decode([Medicine].self, from: medData), !meds.isEmpty {
            medicines = meds
            loadedMedicines = true
        }
        
        var loadedSchedule = false
        if let schedData = defaults.data(forKey: "mr_todaySchedule"),
           let sched = try? JSONDecoder().decode([ScheduledDose].self, from: schedData), !sched.isEmpty {
            todaySchedule = sched
            loadedSchedule = true
        }
        
        var loadedFamily = false
        if let famData = defaults.data(forKey: "mr_familyMembers"),
           let fam = try? JSONDecoder().decode([FamilyMember].self, from: famData), !fam.isEmpty {
            familyMembers = fam
            loadedFamily = true
        }
        
        var loadedVitals = false
        if let vitData = defaults.data(forKey: "mr_vitals"),
           let vit = try? JSONDecoder().decode([VitalRecord].self, from: vitData), !vit.isEmpty {
            vitals = vit
            loadedVitals = true
        }
        
        var loadedContacts = false
        if let conData = defaults.data(forKey: "mr_emergencyContacts"),
           let con = try? JSONDecoder().decode([EmergencyContact].self, from: conData), !con.isEmpty {
            emergencyContacts = con
            loadedContacts = true
        }
        
        var loadedStats = false
        if let statData = defaults.data(forKey: "mr_adherenceStats"),
           let stats = try? JSONDecoder().decode([DayDoseStat].self, from: statData), !stats.isEmpty {
            adherenceStats = stats
            loadedStats = true
        }
        
        var loadedDocs = false
        if let docData = defaults.data(forKey: "mr_medicalDocuments"),
           let docs = try? JSONDecoder().decode([MedicalDocument].self, from: docData), !docs.isEmpty {
            medicalDocuments = docs
            loadedDocs = true
        }
        
        var loadedDoctors = false
        if let docData = defaults.data(forKey: "mr_doctors"),
           let docs = try? JSONDecoder().decode([Doctor].self, from: docData), !docs.isEmpty {
            doctors = docs
            loadedDoctors = true
        }
        
        var loadedAppts = false
        if let apptData = defaults.data(forKey: "mr_appointments"),
           let appts = try? JSONDecoder().decode([DoctorAppointment].self, from: apptData), !appts.isEmpty {
            appointments = appts
            loadedAppts = true
        }
        
        var loadedNotifs = false
        if let notifData = defaults.data(forKey: "mr_notifications"),
           let notifs = try? JSONDecoder().decode([AppNotification].self, from: notifData), !notifs.isEmpty {
            notifications = notifs
            loadedNotifs = true
        }
        
        if let insData = defaults.data(forKey: "mr_insurancePolicies"),
           let ins = try? JSONDecoder().decode([HealthInsurancePolicy].self, from: insData), !ins.isEmpty {
            insurancePolicies = ins
        }
        if insurancePolicies.isEmpty || medicineSavings.isEmpty || dietMealPlans.isEmpty || voiceInteractions.isEmpty {
            initializeInsuranceAndSavings()
        }
        
        if !loadedMedicines || !loadedSchedule || !loadedFamily || !loadedVitals || !loadedContacts || !loadedStats || !loadedDocs || !loadedDoctors || !loadedAppts || !loadedNotifs {
            loadMockData()
        }
        
        unreadNotificationsCount = notifications.filter { !$0.isRead }.count
    }
    
    func loadMockData() {
        let cal = Calendar.current
        let now = Date()
        
        let date8AM = cal.date(bySettingHour: 8, minute: 0, second: 0, of: now) ?? now
        let date1230PM = cal.date(bySettingHour: 12, minute: 30, second: 0, of: now) ?? now
        let date6PM = cal.date(bySettingHour: 18, minute: 0, second: 0, of: now) ?? now
        let date930PM = cal.date(bySettingHour: 21, minute: 30, second: 0, of: now) ?? now
        
        let med1 = Medicine(
            name: "Paracetamol",
            dosage: "500 mg",
            form: .tablet,
            quantityPerDose: 1,
            timing: .afterFood,
            assignedMemberName: "Ayush",
            stockCount: 24,
            refillThreshold: 5,
            expiryDate: cal.date(byAdding: .day, value: 7, to: now) ?? now,
            batchNumber: "PCM-9421",
            instructions: "Take 1 tablet after food for body ache"
        )
        
        let med2 = Medicine(
            name: "Vitamin D3",
            dosage: "1000 IU",
            form: .capsule,
            quantityPerDose: 1,
            timing: .afterFood,
            assignedMemberName: "Ayush",
            stockCount: 15,
            refillThreshold: 5,
            expiryDate: cal.date(byAdding: .month, value: 8, to: now) ?? now,
            batchNumber: "VTD-2201",
            instructions: "Take with warm milk after breakfast"
        )
        
        let med3 = Medicine(
            name: "Atorvastatin",
            dosage: "10 mg",
            form: .tablet,
            quantityPerDose: 1,
            timing: .beforeSleep,
            assignedMemberName: "Ayush",
            stockCount: 18,
            refillThreshold: 5,
            expiryDate: cal.date(byAdding: .month, value: 14, to: now) ?? now,
            batchNumber: "ATV-8820",
            instructions: "Take at bedtime with water"
        )
        
        let med4 = Medicine(
            name: "Metformin",
            dosage: "500 mg",
            form: .tablet,
            quantityPerDose: 1,
            timing: .afterFood,
            assignedMemberName: "Rohan",
            stockCount: 4, // Critical stock!
            refillThreshold: 5,
            expiryDate: cal.date(byAdding: .month, value: 5, to: now) ?? now,
            batchNumber: "MTF-1104",
            instructions: "Take immediately after dinner"
        )
        
        medicines = [med1, med2, med3, med4]
        
        todaySchedule = [
            ScheduledDose(medicineId: med1.id, medicineName: "Paracetamol 500 mg", doseDescription: "1 tablet • After food", scheduledTime: date8AM, isTaken: true, takenAt: date8AM, assignedMemberName: "Ayush"),
            ScheduledDose(medicineId: med2.id, medicineName: "Vitamin D3 1000 IU", doseDescription: "1 capsule • After food", scheduledTime: date1230PM, isTaken: false, assignedMemberName: "Ayush"),
            ScheduledDose(medicineId: med3.id, medicineName: "Atorvastatin 10 mg", doseDescription: "1 tablet • Before sleep", scheduledTime: date6PM, isTaken: false, assignedMemberName: "Ayush"),
            ScheduledDose(medicineId: med4.id, medicineName: "Metformin 500 mg", doseDescription: "1 tablet • After dinner", scheduledTime: date930PM, isTaken: false, assignedMemberName: "Rohan")
        ]
        
        let sunitaVitals = [
            VitalRecord(type: .bloodPressure, value: 118, secondaryValue: 76, status: "Normal"),
            VitalRecord(type: .heartRate, value: 76, status: "Normal"),
            VitalRecord(type: .bloodSugar, value: 95, status: "Normal")
        ]
        
        familyMembers = [
            FamilyMember(name: "Rohan", relation: "Father", age: 58, primaryCondition: "Diabetes", avatarColorHex: "3B82F6", notes: "Low sugar diet prescribed", medicationsCount: 2, phoneNumber: "+91 98200 11223"),
            FamilyMember(name: "Sunita", relation: "Mother", age: 52, primaryCondition: "BP", avatarColorHex: "EC4899", notes: "Allergic to penicillin", medicationsCount: 3, phoneNumber: "+91 98300 44556", vitals: sunitaVitals),
            FamilyMember(name: "Ayush", relation: "You", age: 20, primaryCondition: "General", avatarColorHex: "10B981", notes: "Regular routine", medicationsCount: 3, phoneNumber: "+91 98765 43210"),
            FamilyMember(name: "Aarav", relation: "Brother", age: 10, primaryCondition: "Allergy", avatarColorHex: "F59E0B", notes: "Avoid cold drinks and ice", medicationsCount: 1, phoneNumber: "+91 98400 77889")
        ]
        
        vitals = [
            VitalRecord(type: .heartRate, value: 72, status: "Normal"),
            VitalRecord(type: .heartRate, value: 75, date: Date().addingTimeInterval(-86400), status: "Normal"),
            VitalRecord(type: .heartRate, value: 70, date: Date().addingTimeInterval(-172800), status: "Normal"),
            VitalRecord(type: .heartRate, value: 78, date: Date().addingTimeInterval(-259200), status: "Normal"),
            VitalRecord(type: .heartRate, value: 72, date: Date().addingTimeInterval(-345600), status: "Normal"),
            
            VitalRecord(type: .bloodPressure, value: 118, secondaryValue: 76, status: "Normal"),
            VitalRecord(type: .bloodPressure, value: 120, secondaryValue: 78, date: Date().addingTimeInterval(-86400), status: "Normal"),
            VitalRecord(type: .bloodPressure, value: 116, secondaryValue: 74, date: Date().addingTimeInterval(-172800), status: "Normal"),
            
            VitalRecord(type: .bloodSugar, value: 92, status: "Normal"),
            VitalRecord(type: .bloodSugar, value: 96, date: Date().addingTimeInterval(-86400), status: "Normal"),
            VitalRecord(type: .bloodSugar, value: 89, date: Date().addingTimeInterval(-172800), status: "Normal"),
            
            VitalRecord(type: .temperature, value: 36.6, status: "Normal"),
            VitalRecord(type: .steps, value: 8240, status: "Goal Met"),
            VitalRecord(type: .sleep, value: 7.8, status: "Restful"),
            VitalRecord(type: .weight, value: 68.0, status: "Logged")
        ]
        
        adherenceStats = [
            DayDoseStat(dayShort: "Mon", takenCount: 3, totalCount: 3),
            DayDoseStat(dayShort: "Tue", takenCount: 3, totalCount: 3),
            DayDoseStat(dayShort: "Wed", takenCount: 2, totalCount: 3),
            DayDoseStat(dayShort: "Thu", takenCount: 3, totalCount: 3),
            DayDoseStat(dayShort: "Fri", takenCount: 3, totalCount: 3),
            DayDoseStat(dayShort: "Sat", takenCount: 2, totalCount: 3),
            DayDoseStat(dayShort: "Sun", takenCount: 3, totalCount: 3)
        ]
        
        emergencyContacts = [
            EmergencyContact(name: "Dr. Rajesh Sharma", relationship: "Family Physician", phone: "+91 98111 22334", isPrimary: true),
            EmergencyContact(name: "Rohan", relationship: "Father", phone: "+91 98200 11223", isPrimary: false),
            EmergencyContact(name: "Fortis Emergency", relationship: "Hospital Ambulance", phone: "102", isPrimary: false)
        ]
        
        // Mock Doctors List (Realistic Occupancy & Booked Slots)
        let doc1 = Doctor(
            name: "Dr. Rajesh K. Sharma",
            specialty: "Cardiology",
            hospital: "Fortis Escorts Heart Institute, New Delhi",
            experienceYears: 18,
            rating: 4.9,
            consultationFee: "₹1,200",
            degrees: "MBBS, MD, DM (Cardiology)",
            availableSlots: ["09:30 AM", "11:00 AM", "05:00 PM"],
            filledSlots: ["10:15 AM", "02:30 PM", "04:00 PM"],
            surgerySlots: ["12:00 PM", "01:30 PM"],
            breakSlots: ["02:00 PM"],
            waitingQueueCount: 4,
            avgWaitMinutes: 14,
            roomNumber: "Room 204, OPD Block A",
            isEmergencyAvailable: true
        )
        let doc2 = Doctor(
            name: "Dr. Priya Nair",
            specialty: "Diabetology & Endocrinology",
            hospital: "Apollo Speciality Hospital, Indiranagar",
            experienceYears: 14,
            rating: 4.8,
            consultationFee: "₹950",
            degrees: "MBBS, MD (Medicine), Fellowship in Diab.",
            availableSlots: ["12:00 PM", "04:30 PM"],
            filledSlots: ["10:15 AM", "02:00 PM", "06:30 PM"],
            surgerySlots: ["11:00 AM"],
            breakSlots: ["01:30 PM"],
            waitingQueueCount: 2,
            avgWaitMinutes: 8,
            roomNumber: "Room 108, Speciality Clinic",
            isEmergencyAvailable: false
        )
        let doc3 = Doctor(
            name: "Dr. Amit Verma",
            specialty: "General Medicine & Pulmonology",
            hospital: "AIIMS New Delhi - Department of Medicine",
            experienceYears: 16,
            rating: 4.9,
            consultationFee: "₹800",
            degrees: "MBBS, MD (Chest & General Med)",
            availableSlots: ["09:00 AM", "04:00 PM"],
            filledSlots: ["11:30 AM", "01:00 PM", "03:30 PM"],
            surgerySlots: ["10:30 AM", "02:30 PM"],
            breakSlots: ["01:30 PM"],
            waitingQueueCount: 6,
            avgWaitMinutes: 22,
            roomNumber: "OPD Gate 3, Room 14",
            isEmergencyAvailable: true
        )
        let doc4 = Doctor(
            name: "Dr. Sunita Kulkarni",
            specialty: "Pediatrics & Neonatology",
            hospital: "Max Super Speciality Hospital, Saket",
            experienceYears: 12,
            rating: 4.7,
            consultationFee: "₹900",
            degrees: "MBBS, DCH, DNB (Pediatrics)",
            availableSlots: ["10:00 AM", "05:15 PM"],
            filledSlots: ["11:30 AM", "01:00 PM", "03:45 PM"],
            surgerySlots: ["12:30 PM"],
            breakSlots: ["02:00 PM"],
            waitingQueueCount: 3,
            avgWaitMinutes: 10,
            roomNumber: "Pediatric Wing, Room 302",
            isEmergencyAvailable: true
        )
        let doc5 = Doctor(
            name: "Dr. Arvind Hegde",
            specialty: "Neurology",
            hospital: "Manipal Hospital, HAL Airport Road",
            experienceYears: 20,
            rating: 4.9,
            consultationFee: "₹1,500",
            degrees: "MBBS, MD, DM (Neurology)",
            availableSlots: ["11:00 AM", "03:00 PM"],
            filledSlots: ["09:45 AM", "01:30 PM", "06:00 PM"],
            surgerySlots: ["02:00 PM", "04:30 PM"],
            breakSlots: ["01:00 PM"],
            waitingQueueCount: 5,
            avgWaitMinutes: 18,
            roomNumber: "Neuro Science Tower, Room 512",
            isEmergencyAvailable: false
        )
        let doc6 = Doctor(
            name: "Dr. Raman Mehra",
            specialty: "Orthopedics & Joint Replacement",
            hospital: "Medanta The Medicity, Gurugram",
            experienceYears: 22,
            rating: 4.9,
            consultationFee: "₹1,400",
            degrees: "MBBS, MS (Ortho), M.Ch (Ortho, UK)",
            availableSlots: ["02:30 PM", "05:30 PM"],
            filledSlots: ["09:00 AM", "10:30 AM", "11:45 AM", "04:00 PM"],
            surgerySlots: ["01:00 PM", "01:45 PM"],
            breakSlots: ["02:00 PM"],
            waitingQueueCount: 4,
            avgWaitMinutes: 16,
            roomNumber: "Bone & Joint Center, Room 102",
            isEmergencyAvailable: true
        )
        doctors = [doc1, doc2, doc3, doc4, doc5, doc6]
        
        initializeGovtSchemes()
        initializeInsuranceAndSavings()
        
        // Mock Doctor Appointments
        appointments = [
            DoctorAppointment(
                doctor: doc1,
                patientName: "Ayush",
                appointmentDate: cal.date(byAdding: .day, value: 1, to: now) ?? now,
                timeSlot: "11:00 AM",
                tokenNumber: "TOKEN-#CARD-04",
                status: .confirmed,
                reasonForVisit: "Routine cardiovascular checkup & lipid profile review",
                isVirtual: false
            )
        ]
        
        // Mock Medical Documents
        medicalDocuments = [
            MedicalDocument(
                title: "Comprehensive Lipid Profile & HbA1c",
                category: .labReport,
                doctorOrLabName: "Dr. Lal PathLabs (NABL ISO 15189)",
                date: cal.date(byAdding: .day, value: -4, to: now) ?? now,
                summary: "HbA1c: 6.2% (Good Glycemic Control). Fasting Glucose: 96 mg/dL. Total Cholesterol: 184 mg/dL. Normal renal & hepatic filtration biomarkers.",
                patientName: "Ayush",
                tags: ["Blood Test", "Routine", "Normal", "NABL"],
                isFlaggedForDoctorShift: true,
                keyMetrics: ["HbA1c": "6.2%", "Fasting Glucose": "96 mg/dL", "Cholesterol": "184 mg/dL", "eGFR": "98 mL/min"],
                rawClinicalReportText: """
                SPECIMEN: Venous Whole Blood (Fluoride & EDTA)
                TEST NAME                         RESULT        REFERENCE RANGE      UNIT
                =========================================================================
                Glycosylated Hemoglobin (HbA1c):  6.2           < 5.7 (Normal)       %
                                                                5.7 - 6.4 (Prediabetes)
                                                                >= 6.5 (Diabetes)
                Estimated Average Glucose (eAG):  131           --                   mg/dL
                Fasting Plasma Glucose:           96            70 - 99              mg/dL
                Serum Creatinine:                 0.92          0.70 - 1.30          mg/dL
                eGFR (CKD-EPI Formula):           98            > 90 (Stage 1 Normal)mL/min
                Total Cholesterol:                184           < 200 (Desirable)    mg/dL
                Triglycerides:                    138           < 150 (Normal)       mg/dL
                HDL Cholesterol (Direct):         52            > 40 (Optimal)       mg/dL
                LDL Cholesterol (Calculated):     96            < 100 (Optimal)      mg/dL
                VLDL Cholesterol:                 27.6          5 - 30               mg/dL
                TC / HDL Ratio:                   3.54          < 4.5 (Low Risk)     Ratio
                -------------------------------------------------------------------------
                CLINICAL INTERPRETATION:
                Metabolic profile indicates well-controlled non-insulin glycemic levels. Continue current Metformin therapy with low glycemic index diet. Renal clearance optimal.
                Accreditation: NABL ISO 15189:2012 Certified Lab (Certificate #MC-2041)
                Consultant Pathologist: Dr. Sunita Rao, MD (Pathology), Reg #DMC-49210
                """,
                fileName: "Lipid_HbA1c_Q3_Report.pdf",
                fileSizeString: "1.4 MB"
            ),
            MedicalDocument(
                title: "2D Echocardiogram & Color Doppler",
                category: .diagnosticScan,
                doctorOrLabName: "Fortis Escorts Heart Institute",
                date: cal.date(byAdding: .month, value: -2, to: now) ?? now,
                summary: "Left ventricular ejection fraction (LVEF) 64%. Normal chamber dimensions. Preserved systolic and diastolic performance.",
                patientName: "Ayush",
                tags: ["Cardio", "Echo", "LVEF 64%", "Doppler"],
                isFlaggedForDoctorShift: true,
                keyMetrics: ["LVEF": "64%", "Chamber Size": "Normal", "Doppler": "Class I", "RVSP": "24 mmHg"],
                rawClinicalReportText: """
                EXAMINATION: Transthoracic 2D Echocardiography with Color Doppler Imaging
                CLINICAL INDICATION: Routine cardiovascular monitoring in hypertensive patient
                -------------------------------------------------------------------------
                MEASUREMENTS:
                • Left Ventricular Internal Diameter (Diastole): 46 mm (Normal: 35 - 53 mm)
                • Left Ventricular Internal Diameter (Systole):  29 mm (Normal: 22 - 35 mm)
                • Interventricular Septal Thickness (IVSd):      9.8 mm (Normal: 6 - 11 mm)
                • Left Ventricular Posterior Wall (LVPWd):       9.2 mm (Normal: 6 - 11 mm)
                • Left Atrial Dimension (LA Diameter):          34 mm (Normal: 30 - 40 mm)
                • Aortic Root Diameter:                         31 mm (Normal: 20 - 37 mm)
                • LVEF (Modified Simpson's Biplane):            64% (Normal: 55 - 70%)
                -------------------------------------------------------------------------
                VALVULAR MORPHOLOGY & DOPPLER:
                - Mitral Valve: E/A ratio 1.25. Deceleration time 182 ms. No mitral regurgitation.
                - Aortic Valve: Trileaflet, non-calcified. Peak systolic velocity 1.32 m/s. No aortic regurgitation.
                - Tricuspid Valve: Annular plane systolic excursion (TAPSE) 22 mm. Estimated RVSP 24 mmHg (Normal < 35 mmHg).
                - Pericardium: Free of effusion or thickening.
                IMPRESSION:
                Normal LV internal dimensions with normal systolic and diastolic function. No regional wall motion abnormalities at rest.
                Cardiologist: Dr. Rajesh K. Sharma, MD, DM (Cardiology), FACC
                """,
                fileName: "Fortis_2D_Echo_ColorDoppler.pdf",
                fileSizeString: "3.2 MB"
            ),
            MedicalDocument(
                title: "Chest X-Ray PA View",
                category: .diagnosticScan,
                doctorOrLabName: "Apollo Diagnostics",
                date: cal.date(byAdding: .month, value: -5, to: now) ?? now,
                summary: "Bilateral lung fields clear. Normal bronchovascular markings. Costophrenic sulci sharp. Normal cardiothoracic ratio.",
                patientName: "Ayush",
                tags: ["X-Ray", "Chest", "Clear", "DICOM"],
                isFlaggedForDoctorShift: true,
                keyMetrics: ["Lungs": "Clear", "CTR": "0.45", "Angles": "Sharp"],
                rawClinicalReportText: """
                TECHNIQUE: High-kV Digital Radiography of Chest, Postero-Anterior (PA) View
                PATIENT POSITION: Erect full inspiration
                -------------------------------------------------------------------------
                FINDINGS:
                • Trachea is midline. Mediastinal contours and hila appear normal.
                • Cardiothoracic ratio is 0.45, within normal anatomical limits (< 0.50).
                • Both lungs are clear and normally expanded without evidence of focal consolidation, infiltration, or pneumothorax.
                • Costophrenic and cardiophrenic angles are acute and clear bilaterally.
                • Osseous thoracic cage and soft tissue structures unremarkable.
                IMPRESSION:
                No active cardiopulmonary lesion detected.
                Consultant Radiologist: Dr. Arvind Swaminathan, DMRD, DNB (Radiodiagnosis)
                """,
                fileName: "Apollo_Chest_XRay_PA.dcm",
                fileSizeString: "8.5 MB"
            ),
            MedicalDocument(
                title: "Hospital Discharge Summary",
                category: .dischargeSummary,
                doctorOrLabName: "Max Super Speciality Hospital",
                date: cal.date(byAdding: .month, value: -8, to: now) ?? now,
                summary: "Acute viral gastroenteritis. Rehydrated, vitals normalized. Discharged hemodynamically stable with oral maintenance protocol.",
                patientName: "Ayush",
                tags: ["Discharge", "Recovered", "Max Hospital"],
                isFlaggedForDoctorShift: true,
                keyMetrics: ["Stay": "36 Hours", "Outcome": "Stable", "BP at Discharge": "122/80 mmHg"],
                rawClinicalReportText: """
                ADMISSION DIAGNOSIS: Acute Infectious Gastroenteritis with Moderate Dehydration
                HOSPITAL STAY: 36 Hours (IPD Ward 408)
                -------------------------------------------------------------------------
                COURSE IN HOSPITAL:
                Patient presented with vomiting and dehydration. Treated with IV Ringer Lactate and Ondansetron. Stool culture revealed no bacterial pathogens. Oral rehydration salt therapy tolerated well. Vitals normalized within 24 hours.
                DISCHARGE MEDICATIONS:
                1. Probiotic capsules (Lactobacillus GG) - 1 cap twice daily x 7 days
                2. ORS sachet in 1 liter boiled water - consume throughout the day x 3 days
                DIETARY RESTRICTIONS:
                Avoid raw unpasteurized dairy, oily foods, and spicy gravies for 10 days. Soft khichdi, curd rice, and coconut water recommended.
                Attending Physician: Dr. Amit Verma, MD (Internal Medicine)
                """,
                fileName: "Max_Discharge_Summary_Signed.pdf",
                fileSizeString: "2.4 MB"
            )
        ]
        
        // Mock Notifications with Low Stock & Expiry
        notifications = [
            AppNotification(
                title: "Low Stock: Metformin 500 mg",
                message: "Only 4 tablets remaining in your medicine kit! Tap 1-Tap Quick Refill to add 30 pills.",
                type: .lowStock,
                timestamp: now.addingTimeInterval(-1800),
                isRead: false,
                relatedMedicineId: med4.id,
                actionTitle: "Quick Refill"
            ),
            AppNotification(
                title: "Medicine Expiry Warning: Paracetamol",
                message: "Batch PCM-9421 expires in 7 days! Please replace or reorder a fresh batch before expiration.",
                type: .expiryAlert,
                timestamp: now.addingTimeInterval(-7200),
                isRead: false,
                relatedMedicineId: med1.id,
                actionTitle: "Reorder Safe Batch"
            ),
            AppNotification(
                title: "Doctor Appointment Tomorrow",
                message: "Appointment confirmed with Dr. Rajesh K. Sharma at Fortis at 11:00 AM. Token #CARD-04.",
                type: .doctorAppointment,
                timestamp: now.addingTimeInterval(-14400),
                isRead: false,
                relatedDoctorId: doc1.id
            ),
            AppNotification(
                title: "Dose Reminder: Vitamin D3",
                message: "Scheduled for 12:30 PM • 1 capsule after food. Keep your daily routine consistent!",
                type: .doseReminder,
                timestamp: now.addingTimeInterval(-21600),
                isRead: true,
                relatedMedicineId: med2.id
            )
        ]
    }
    
    // MARK: - Doctor Booking Action
    func bookAppointment(doctor: Doctor, slot: String, reason: String, patientName: String = "Ayush") {
        if let docIndex = doctors.firstIndex(where: { $0.id == doctor.id }) {
            doctors[docIndex].availableSlots.removeAll(where: { $0 == slot })
            if !doctors[docIndex].filledSlots.contains(slot) {
                doctors[docIndex].filledSlots.append(slot)
            }
        }
        
        let token = "TOKEN-#\(String(doctor.specialty.prefix(4)).uppercased())-\(Int.random(in: 12...48))"
        let newApt = DoctorAppointment(
            doctor: doctor,
            patientName: patientName,
            appointmentDate: Date(),
            timeSlot: slot,
            tokenNumber: token,
            status: .confirmed,
            reasonForVisit: reason.isEmpty ? "Specialist Consultation" : reason,
            isVirtual: false
        )
        appointments.insert(newApt, at: 0)
        
        let notif = AppNotification(
            title: "Appointment Booked: \(doctor.name)",
            message: "Slot \(slot) confirmed. Token #\(token). Please report to \(doctor.roomNumber), \(doctor.hospital).",
            type: .doctorAppointment,
            timestamp: Date(),
            isRead: false,
            relatedDoctorId: doctor.id
        )
        notifications.insert(notif, at: 0)
        unreadNotificationsCount += 1
        HapticManager.shared.notification(type: .success)
    }
    
    // MARK: - National & State Healthcare Schemes Database
    func initializeGovtSchemes() {
        let step1 = SchemeStep(
            id: 1,
            title: "Verify Name in Beneficiary Database",
            detail: "Check if your family is listed in the SECC 2011 registry via Mera PMJAY portal (mera.pmjay.gov.in) or visit your nearest Common Service Centre (CSC) with your Ration Card.",
            tip: "You can also dial 14555 from any mobile phone for instant Aadhaar verification."
        )
        let step2 = SchemeStep(
            id: 2,
            title: "Generate Ayushman Golden Card & ABHA ID",
            detail: "Visit any empanelled government or private hospital kiosk (Ayushman Mitra Helpdesk) or CSC with your Aadhaar Card. Complete free biometric KYC to instantly print your PVC Golden Card.",
            tip: "Golden card generation is 100% free of charge."
        )
        let step3 = SchemeStep(
            id: 3,
            title: "Locate Nearest Empanelled Hospital",
            detail: "Over 27,000 public and private hospitals (including AIIMS, Apollo, Fortis, Max, Narayana) offer cashless treatment across 1,949 pre-approved medical and surgical procedures.",
            tip: "Look for the green 'Ayushman Mitra' desk at the hospital entrance."
        )
        let step4 = SchemeStep(
            id: 4,
            title: "Cashless Admission & Complete Surgery Package",
            detail: "Present your Ayushman Card at admission. The hospital will process pre-authorization. Zero out-of-pocket expenses for room charges, surgeon fees, ICU, medicines, implants, and diagnostic tests.",
            tip: "Coverage includes 3 days pre-hospitalization and 15 days post-discharge medications."
        )
        
        let ayushman = GovtHealthScheme(
            name: "Ayushman Bharat - PM-JAY",
            acronym: "AB-PMJAY",
            ministry: "National Health Authority (NHA) & MoHFW",
            coverageAmount: "₹5 Lakh / Year",
            category: "Insurance",
            summary: "World's largest government-funded healthcare assurance scheme providing ₹5,00,000 secondary and tertiary cashless health coverage per family per year.",
            fullDescription: "Ayushman Bharat Pradhan Mantri Jan Arogya Yojana (AB-PMJAY) provides cashless hospitalization cover of up to ₹5 Lakh per annum per family across 27,000+ public and private empanelled hospitals in India. It covers 12+ Crore vulnerable rural and urban families (over 55 Crore citizens) with no cap on family size, age, or gender. Pre-existing conditions are covered from day one.",
            keyBenefits: [
                "₹5,00,000 coverage per family per year for secondary and tertiary hospitalization",
                "100% cashless and completely paperless treatment across all 27,000+ empanelled hospitals nationwide",
                "Covers 1,949 treatments including open heart surgery, knee replacements, cancer chemotherapy & neurosurgery",
                "All pre-existing medical conditions covered from Day 1 with zero waiting periods",
                "Pre-hospitalization (3 days) & post-hospitalization (15 days) diagnostics, food, and medicines included"
            ],
            eligibilityChecklist: [
                "Household listed in Socio-Economic Caste Census (SECC 2011) database",
                "Hold an active Antyodaya Anna Yojana (AAY) or Priority Household (PHH) Ration Card",
                "Do not own a motorized 4-wheeler or mechanized agricultural equipment",
                "No member is a regular government employee or earning > ₹2.5 Lakh/yr",
                "Valid Aadhaar Card linked with active mobile number"
            ],
            documentsRequired: [
                "Aadhaar Card",
                "Ration Card / BPL Card",
                "Active Mobile Number",
                "Passport Size Photograph",
                "Income Certificate (if applicable)"
            ],
            stepsToAvail: [step1, step2, step3, step4],
            tollFreeHelpline: "14555",
            officialPortalURL: "https://pmjay.gov.in",
            badgeColorHex: "F59E0B",
            iconName: "shield.lefthalf.filled"
        )
        
        // Scheme 2: Jan Aushadhi Generic Medicines
        let jspStep1 = SchemeStep(
            id: 1,
            title: "Get Generic Prescription from Doctor",
            detail: "Ask your consulting physician to write the generic formulation salt name (e.g. Paracetamol 500mg, Metformin 500mg, Telmisartan 40mg) on your prescription.",
            tip: "Doctors in government hospitals are legally mandated to write generic chemical names."
        )
        let jspStep2 = SchemeStep(
            id: 2,
            title: "Locate Nearest Jan Aushadhi Kendra",
            detail: "There are over 10,000 Pradhan Mantri Bhartiya Janaushadhi Kendras (PMBJK) operating across all districts in India, often located near government hospitals and bus stations.",
            tip: "Use the official 'Jan Aushadhi Sugam' mobile app to check real-time medicine stock near you."
        )
        let jspStep3 = SchemeStep(
            id: 3,
            title: "Purchase Quality Medicines at 50% - 90% Discount",
            detail: "Present your prescription and buy WHO-GMP certified high quality medicines at a fraction of branded market retail price. Also get ₹1 biodegradable Suvidha sanitary pads.",
            tip: "All medicines undergo double batch testing at NABL-accredited government laboratories."
        )
        
        let janAushadhi = GovtHealthScheme(
            name: "Pradhan Mantri Bhartiya Janaushadhi Pariyojana",
            acronym: "PMBJP",
            ministry: "Pharmaceuticals & Medical Devices Bureau of India (PMBI)",
            coverageAmount: "50% - 90% Off",
            category: "Generic Meds",
            summary: "Access 1,965 high quality generic medicines and 293 surgical devices at 50% to 90% lower cost than branded market medicines through 10,000+ Kendras.",
            fullDescription: "PMBJP ensures that no Indian citizen is deprived of life-saving medicines due to high prices. Over 10,000 dedicated Jan Aushadhi Kendras dispense 1,965 generic medicines covering cardiovascular, diabetes, oncology, pain relief, antibiotics, vitamins, and nutraceuticals. Every medicine matches branded equivalents in bioavailability, safety, and chemical efficacy.",
            keyBenefits: [
                "50% to 90% cheaper than branded retail market medications",
                "1,965 generic medications and 293 surgical instruments and diagnostic test strips",
                "WHO-GMP certified manufacturing and double batch NABL laboratory quality tested",
                "Suvidha Oxo-biodegradable sanitary pads available for just ₹1 per pad",
                "Open to all citizens without any income certificates or ration cards required"
            ],
            eligibilityChecklist: [
                "Open to 100% of Indian residents without restriction",
                "Valid medical prescription from any registered MBBS/MD medical practitioner",
                "No income ceiling, BPL card, or age limitation required"
            ],
            documentsRequired: [
                "Doctor's Prescription (Physical or Digital)",
                "No identity proof mandated for routine OTC medicines"
            ],
            stepsToAvail: [jspStep1, jspStep2, jspStep3],
            tollFreeHelpline: "1800-180-8080",
            officialPortalURL: "https://janaushadhi.gov.in",
            badgeColorHex: "10B981",
            iconName: "pills.fill"
        )
        
        // Scheme 3: ABHA Digital Health Card
        let abha = GovtHealthScheme(
            name: "Ayushman Bharat Health Account",
            acronym: "ABHA",
            ministry: "National Health Authority (Ayushman Bharat Digital Mission)",
            coverageAmount: "14-Digit Health ID",
            category: "Digital Health",
            summary: "Unified 14-digit digital health account allowing paperless sharing of lab reports, prescriptions, and scans across clinics, hospitals, and diagnostic centres.",
            fullDescription: "ABHA is India's national digital health identifier that links your longitudinal medical records across all healthcare providers. With ABHA, patients can skip long OPD queue lines by scanning a QR code at hospital registration desks, grant consent to doctors to view historic blood tests and MRI scans, and store all family health records in one secure government-certified vault.",
            keyBenefits: [
                "Instant Scan & Share OPD tokens at government hospitals - skip 2-hour registration lines",
                "Unified digital locker for lifetime medical records, lab reports & discharge notes",
                "Patient-controlled consent: doctors only view records you explicitly approve on your phone",
                "Seamless interoperability between AIIMS, Apollo, Max, and local diagnostic labs",
                "Direct integration with MediRoutine Medical History Vault"
            ],
            eligibilityChecklist: [
                "All Indian citizens, NRIs, and residents",
                "Aadhaar Number or Driving License for identity verification",
                "Active mobile number linked to Aadhaar for OTP"
            ],
            documentsRequired: [
                "Aadhaar Card (recommended) or Driving License",
                "Mobile Phone for OTP authentication"
            ],
            stepsToAvail: [
                SchemeStep(id: 1, title: "Create 14-Digit ABHA Number", detail: "Enter your Aadhaar number on healthid.ndhm.gov.in or generate right inside MediRoutine.", tip: "Takes less than 60 seconds with Aadhaar OTP."),
                SchemeStep(id: 2, title: "Create Personalized ABHA Address", detail: "Choose an easy health handle like yourname@abdm to receive lab records directly from diagnostics centers.", tip: "Works like an email or UPI ID for your health data."),
                SchemeStep(id: 3, title: "Scan & Share at Hospital OPDs", detail: "Scan the hospital's ABDM QR code at the counter to generate an instant OPD ticket without filling physical paper forms.", tip: "Saves up to 45 minutes at hospital entry.")
            ],
            tollFreeHelpline: "1800-11-4477",
            officialPortalURL: "https://abdm.gov.in",
            badgeColorHex: "06B6D4",
            iconName: "qrcode.viewfinder"
        )
        
        // Scheme 4: Mission Indradhanush (Immunization)
        let indradhanush = GovtHealthScheme(
            name: "Intensified Mission Indradhanush",
            acronym: "IMI 5.0",
            ministry: "Ministry of Health and Family Welfare (MoHFW)",
            coverageAmount: "100% Free Vaccines",
            category: "Maternal/Child",
            summary: "Comprehensive universal immunization program providing free life-saving vaccines against 12 vaccine-preventable diseases to children and pregnant women.",
            fullDescription: "Mission Indradhanush targets unvaccinated and partially vaccinated pregnant women and children up to 5 years of age. Vaccines are administered free of charge at all Primary Health Centres (PHCs), Community Health Centres (CHCs), and Anganwadis against Diphtheria, Pertussis, Tetanus, Polio, Measles, Rubella, severe childhood Tuberculosis, Rotavirus, and Hepatitis B.",
            keyBenefits: [
                "Free protection against 12 fatal childhood diseases including TB, Polio, Measles & Hepatitis B",
                "Doorstep vaccination drives in rural, tribal, and urban slum clusters",
                "Digital tracking of vaccination dates via U-WIN platform (uwin.mohfw.gov.in)",
                "Complimentary nutritional counseling and mother-child health booklet"
            ],
            eligibilityChecklist: [
                "All infants and children up to 5 years of age",
                "All pregnant women requiring Tetanus-Diphtheria (Td) immunization",
                "No income or social criteria - universal free coverage for all"
            ],
            documentsRequired: [
                "Child's Birth Certificate or Hospital Discharge Slip",
                "Mother's Aadhaar Card",
                "Mother & Child Protection (MCP) Card"
            ],
            stepsToAvail: [
                SchemeStep(id: 1, title: "Locate Nearest Vaccination Centre", detail: "Visit your local government hospital, dispensary, or village Anganwadi centre on Village Health Sanitation & Nutrition Day (VHSND).", tip: "Held on Wednesdays or Fridays in most states."),
                SchemeStep(id: 2, title: "Register on U-WIN Portal", detail: "Track your child's immunization schedule digitally to receive SMS reminders for upcoming vaccine doses.", tip: "Instant QR-coded vaccine certificate issued upon injection.")
            ],
            tollFreeHelpline: "1075",
            officialPortalURL: "https://uwin.mohfw.gov.in",
            badgeColorHex: "8B5CF6",
            iconName: "cross.vial.fill"
        )
        
        // Scheme 5: Janani Suraksha Yojana (Maternal Health)
        let jsy = GovtHealthScheme(
            name: "Janani Suraksha Yojana",
            acronym: "JSY",
            ministry: "National Health Mission (NHM)",
            coverageAmount: "₹1,400 Cash + Free Delivery",
            category: "Maternal/Child",
            summary: "Safe motherhood intervention scheme promoting institutional delivery with direct cash assistance and free transport for pregnant women.",
            fullDescription: "Janani Suraksha Yojana (JSY) is a flagship safe motherhood initiative under the National Health Mission. It aims to reduce maternal and neonatal mortality by promoting institutional deliveries in government health facilities. Eligible mothers receive direct cash assistance (₹1,400 in rural areas and ₹1,000 in urban areas), free institutional delivery, free Caesarean section if required, and free ambulance transport.",
            keyBenefits: [
                "Direct cash assistance deposited to mother's bank account upon delivery",
                "100% free delivery, medicines, diagnostic tests, blood transfusion, and food in hospital",
                "Free pick-and-drop ambulance transport from home to health facility via 102/108",
                "Post-natal care checkups for 42 days following childbirth"
            ],
            eligibilityChecklist: [
                "Pregnant women aged 19 years and above",
                "BPL or SC/ST category in High Performing States (universal in Low Performing States)",
                "Delivering in government health facility or accredited private hospital"
            ],
            documentsRequired: [
                "BPL Ration Card or SC/ST Certificate",
                "Aadhaar Card",
                "Bank Account Passbook (for direct benefit transfer)",
                "MCP Card / Antenatal Registration Slip"
            ],
            stepsToAvail: [
                SchemeStep(id: 1, title: "Early Antenatal Registration (ANC)", detail: "Register pregnancy with your local ASHA worker or Primary Health Centre within the first trimester.", tip: "Receive your Mother & Child Protection Card."),
                SchemeStep(id: 2, title: "Institutional Delivery", detail: "Deliver at a government hospital or empanelled private maternity nursing home.", tip: "Dial 102 for free government ambulance transport."),
                SchemeStep(id: 3, title: "Receive Direct Cash Transfer", detail: "ASHA worker facilitates instant discharge cash processing directly into the mother's DBT-linked bank account.", tip: "Funds credited within 7 business days.")
            ],
            tollFreeHelpline: "104",
            officialPortalURL: "https://nhm.gov.in",
            badgeColorHex: "EC4899",
            iconName: "heart.fill"
        )
        
        // Scheme 6: National Programme for Health Care of the Elderly
        let nphce = GovtHealthScheme(
            name: "National Programme for Health Care of the Elderly",
            acronym: "NPHCE",
            ministry: "Ministry of Health & Family Welfare",
            coverageAmount: "Free Geriatric Care",
            category: "Elderly",
            summary: "Dedicated specialized healthcare for senior citizens aged 60+ including dedicated geriatric OPDs, free medicines, physiotherapy, and assistive devices.",
            fullDescription: "NPHCE provides dedicated healthcare facilities to senior citizens aged 60 and above at all levels of the government health system. Services include dedicated weekly geriatric clinics, priority fast-track queues at OPD counters and pharmacies, dedicated 10-bed geriatric wards in district hospitals, and rehabilitation/physiotherapy services.",
            keyBenefits: [
                "Dedicated fast-track OPD counters and priority drug dispensing for seniors",
                "Free routine screenings for diabetes, hypertension, arthritis, and vision loss",
                "Free physiotherapy and mobility aids (walking sticks, hearing aids, spectacles)",
                "Specialized geriatric wards in district and regional medical institutes"
            ],
            eligibilityChecklist: [
                "All senior citizens aged 60 years and above",
                "Any resident of India regardless of economic bracket"
            ],
            documentsRequired: [
                "Any Age Proof (Aadhaar Card, Voter ID, or Senior Citizen Card)"
            ],
            stepsToAvail: [
                SchemeStep(id: 1, title: "Visit Geriatric Clinic at District Hospital", detail: "Visit the dedicated Senior Citizen OPD wing on designated clinic days (usually Tuesday & Thursday mornings).", tip: "Look for the green fast-track senior citizen queue banner."),
                SchemeStep(id: 2, title: "Get Comprehensive Health Evaluation", detail: "Receive complimentary screening for cardiovascular health, bone density, cataract, and cognitive wellness with zero registration charges.", tip: "Free monthly chronic medications provided.")
            ],
            tollFreeHelpline: "14567",
            officialPortalURL: "https://mohfw.gov.in",
            badgeColorHex: "3B82F6",
            iconName: "person.crop.circle.badge.plus"
        )
        
        govtSchemes = [ayushman, janAushadhi, abha, indradhanush, jsy, nphce]
    }
    
    // MARK: - Health Insurance & Money Saving Medicine & Diet Plan Features
    func addInsurancePolicy(_ policy: HealthInsurancePolicy) {
        insurancePolicies.insert(policy, at: 0)
        let notif = AppNotification(
            title: "Insurance Policy Added",
            message: "\(policy.insurerName) (\(policy.policyNumber)) saved securely in your MediRoutine Vault.",
            type: .healthAlert,
            timestamp: Date(),
            isRead: false
        )
        notifications.insert(notif, at: 0)
        unreadNotificationsCount += 1
        HapticManager.shared.notification(type: .success)
    }
    
    func deleteInsurancePolicy(id: UUID) {
        insurancePolicies.removeAll(where: { $0.id == id })
        HapticManager.shared.impact(style: .medium)
    }
    
    func askVoiceAssistant(question: String) {
        let qLower = question.lowercased()
        var answer = ""
        var category = "General Health"
        var isEmergency = false
        var suggestion: String? = nil
        
        if qLower.contains("paracetamol") && qLower.contains("metformin") {
            answer = "Standard Paracetamol and Metformin do not have direct severe drug-drug interactions. Ensure you stay well-hydrated and take Metformin with or immediately after food to avoid stomach upset."
            category = "Drug Interaction"
            suggestion = "Take Metformin with food"
        } else if qLower.contains("generic") || qLower.contains("save") || qLower.contains("money") || qLower.contains("aushadhi") {
            answer = "PM Jan Aushadhi generic medicines have identical chemical composition, efficacy, and safety as branded drugs, costing 50% to 85% less. Look for WHO-GMP certified generic substitutions."
            category = "Cost Saving"
            suggestion = "View Generic Price Comparison"
        } else if qLower.contains("missed") || qLower.contains("forgot") {
            answer = "If you missed a chronic medication like BP or diabetes pills, take it as soon as you remember unless it is almost time for your next dose. Never take a double dose to compensate."
            category = "Missed Dose"
            suggestion = "Log pill status in Today's Schedule"
        } else if qLower.contains("chest pain") || qLower.contains("emergency") || qLower.contains("breath") {
            answer = "Severe chest pain, sudden breathlessness, or dizziness requires immediate medical attention. Please tap the Emergency SOS button immediately or dial 112 / 102."
            category = "Critical Emergency"
            isEmergency = true
            suggestion = "Tap SOS for immediate emergency assistance"
        } else if qLower.contains("diet") || qLower.contains("food") || qLower.contains("eat") {
            answer = "A low-glycemic, high-fiber diet rich in green vegetables, whole grains, and lean proteins helps maintain steady blood glucose and stable arterial blood pressure."
            category = "Diet & Nutrition"
            suggestion = "Check Clinical Diet Plan"
        } else if qLower.contains("insurance") || qLower.contains("claim") || qLower.contains("cashless") {
            answer = "For planned hospitalization, notify your TPA / Hospital Insurance desk 48 hours prior. For emergency admissions, submit your e-card within 24 hours of hospital entry."
            category = "Insurance Claim"
            suggestion = "Show Digital Insurance Card"
        } else {
            answer = "Based on your clinical profile, maintaining consistent dosage timing, monitoring vitals daily, and staying hydrated will support your routine. Consult your physician for dosage adjustments."
            category = "Routine Wellness"
            suggestion = "Track Daily Vitals"
        }
        
        let record = VoiceHealthInteraction(
            userQuestion: question,
            spokenAnswer: answer,
            timestamp: Date(),
            category: category,
            isEmergencyWarning: isEmergency,
            actionSuggestion: suggestion
        )
        voiceInteractions.insert(record, at: 0)
        HapticManager.shared.notification(type: isEmergency ? .error : .success)
    }
    
    func initializeInsuranceAndSavings() {
        let cal = Calendar.current
        let now = Date()
        
        // 1. Initial Health Insurance Policies
        if insurancePolicies.isEmpty {
            let policy1 = HealthInsurancePolicy(
                insurerName: "Star Health & Allied Insurance",
                policyNumber: "SH-COMP-2026-992144",
                planName: "Family Health Optima Comprehensive",
                policyHolderName: "Ayush Sharma",
                sumInsured: "₹15,00,000",
                remainingBalance: "₹14,20,000",
                validFrom: cal.date(byAdding: .month, value: -3, to: now) ?? now,
                validTill: cal.date(byAdding: .month, value: 9, to: now) ?? now,
                tpaName: "Medi Assist TPA Services Ltd",
                tpaIdNumber: "MA-77401928-A",
                cashlessHelpline: "1800 425 2255",
                networkHospitalsCount: 14200,
                coveredMembers: ["Ayush (Self)", "Rohan (Father)", "Sunita (Mother)"],
                roomRentLimit: "Single Private A/C Room (No Sub-limit)",
                preHospitalizationDays: 60,
                postHospitalizationDays: 90,
                copayPercentage: "0% (Zero Copayment)",
                cardColorHex: "0284C7",
                isEmergencyCashlessActive: true
            )
            
            let policy2 = HealthInsurancePolicy(
                insurerName: "HDFC ERGO General Insurance",
                policyNumber: "HD-SEC-8820194-01",
                planName: "Optima Secure 4X Coverage",
                policyHolderName: "Ayush Sharma",
                sumInsured: "₹25,00,000",
                remainingBalance: "₹25,00,000",
                validFrom: cal.date(byAdding: .month, value: -1, to: now) ?? now,
                validTill: cal.date(byAdding: .month, value: 11, to: now) ?? now,
                tpaName: "HDFC ERGO In-House Cashless Desk",
                tpaIdNumber: "HE-9012481",
                cashlessHelpline: "022 6234 6234",
                networkHospitalsCount: 13000,
                coveredMembers: ["Ayush (Self)", "Priya (Spouse)"],
                roomRentLimit: "Any Room Category Up to Suite",
                preHospitalizationDays: 60,
                postHospitalizationDays: 180,
                copayPercentage: "0% (Zero Copayment)",
                cardColorHex: "7C3AED",
                isEmergencyCashlessActive: true
            )
            
            let policy3 = HealthInsurancePolicy(
                insurerName: "Ayushman Bharat PM-JAY",
                policyNumber: "AB-PMJAY-9102-4412-88",
                planName: "Pradhan Mantri Jan Arogya Yojana",
                policyHolderName: "Ayush Sharma",
                sumInsured: "₹5,00,000",
                remainingBalance: "₹5,00,000",
                validFrom: cal.date(byAdding: .year, value: -1, to: now) ?? now,
                validTill: cal.date(byAdding: .year, value: 2, to: now) ?? now,
                tpaName: "National Health Authority (NHA)",
                tpaIdNumber: "ABHA-9912048",
                cashlessHelpline: "14555",
                networkHospitalsCount: 28500,
                coveredMembers: ["All Enrolled Family Beneficiaries"],
                roomRentLimit: "General & Semi-Private Ward (Govt & Empanelled)",
                preHospitalizationDays: 3,
                postHospitalizationDays: 15,
                copayPercentage: "0% (100% Free Treatment)",
                cardColorHex: "059669",
                isEmergencyCashlessActive: true
            )
            
            insurancePolicies = [policy1, policy2, policy3]
        }
        
        // 2. Medicine Price Comparisons & Savings
        if medicineSavings.isEmpty {
            medicineSavings = [
                MedicinePriceComparison(
                    brandedName: "Crocin 650 Advance",
                    genericName: "Paracetamol 650 mg",
                    manufacturer: "GSK Pharmaceuticals",
                    brandedPrice: 32.00,
                    genericPrice: 6.50,
                    packageSize: "Strip of 15 Tablets",
                    dosageForm: "Tablet",
                    janAushadhiAvailable: true,
                    savingsTip: "Saves ₹25.50 per strip with exact same chemical bio-equivalence and antipyretic efficacy."
                ),
                MedicinePriceComparison(
                    brandedName: "Glycomet-GP 2",
                    genericName: "Metformin 500mg + Glimepiride 2mg",
                    manufacturer: "USV Private Limited",
                    brandedPrice: 145.00,
                    genericPrice: 28.00,
                    packageSize: "Strip of 15 Tablets",
                    dosageForm: "Tablet",
                    janAushadhiAvailable: true,
                    savingsTip: "Saves ₹117.00 per month (81% cheaper) for chronic type-2 diabetes management."
                ),
                MedicinePriceComparison(
                    brandedName: "Telma 40",
                    genericName: "Telmisartan 40 mg",
                    manufacturer: "Glenmark Pharmaceuticals",
                    brandedPrice: 118.00,
                    genericPrice: 14.00,
                    packageSize: "Strip of 15 Tablets",
                    dosageForm: "Tablet",
                    janAushadhiAvailable: true,
                    savingsTip: "Saves ₹104.00 (88% reduction) with identical blood pressure lowering efficacy."
                ),
                MedicinePriceComparison(
                    brandedName: "Rosuvas 10",
                    genericName: "Rosuvastatin 10 mg",
                    manufacturer: "Sun Pharma",
                    brandedPrice: 245.00,
                    genericPrice: 35.00,
                    packageSize: "Strip of 10 Tablets",
                    dosageForm: "Tablet",
                    janAushadhiAvailable: true,
                    savingsTip: "Saves ₹210.00 (86% savings) on daily cholesterol lipid-lowering therapy."
                ),
                MedicinePriceComparison(
                    brandedName: "Pan-D",
                    genericName: "Pantoprazole 40mg + Domperidone 30mg",
                    manufacturer: "Alkem Laboratories",
                    brandedPrice: 198.00,
                    genericPrice: 32.00,
                    packageSize: "Strip of 10 Capsules",
                    dosageForm: "Capsule",
                    janAushadhiAvailable: true,
                    savingsTip: "Saves ₹166.00 per strip with identical acid reflux and gastric relief."
                ),
                MedicinePriceComparison(
                    brandedName: "Montair-LC",
                    genericName: "Montelukast 10mg + Levocetirizine 5mg",
                    manufacturer: "Cipla Limited",
                    brandedPrice: 210.00,
                    genericPrice: 38.00,
                    packageSize: "Strip of 10 Tablets",
                    dosageForm: "Tablet",
                    janAushadhiAvailable: true,
                    savingsTip: "Saves ₹172.00 on anti-allergy and respiratory relief."
                ),
                MedicinePriceComparison(
                    brandedName: "Atorva 20",
                    genericName: "Atorvastatin 20 mg",
                    manufacturer: "Zydus Healthcare",
                    brandedPrice: 230.00,
                    genericPrice: 30.00,
                    packageSize: "Strip of 10 Tablets",
                    dosageForm: "Tablet",
                    janAushadhiAvailable: true,
                    savingsTip: "Saves ₹200.00 on cardiac protection and LDL reduction."
                ),
                MedicinePriceComparison(
                    brandedName: "Azithral 500",
                    genericName: "Azithromycin 500 mg",
                    manufacturer: "Alembic Pharmaceuticals",
                    brandedPrice: 135.00,
                    genericPrice: 44.00,
                    packageSize: "Strip of 5 Tablets",
                    dosageForm: "Tablet",
                    janAushadhiAvailable: true,
                    savingsTip: "Saves ₹91.00 on antibiotic therapy."
                )
            ]
        }
        
        // 3. Clinical Diet & Nutrition Plans
        if dietMealPlans.isEmpty {
            dietMealPlans = [
                DietMealPlan(
                    mealTime: "Breakfast",
                    optimalTime: "08:30 AM",
                    title: "Heart & Sugar Guard Oats Bowl",
                    calories: 340,
                    glycemicIndex: "Low GI (35)",
                    recommendedFoods: [
                        "Rolled whole-grain oats with chia seeds & flaxseeds",
                        "Unsweetened almond milk or skimmed milk",
                        "Handful of walnuts and pinch of Ceylon cinnamon"
                    ],
                    medicinesToTakeWith: [
                        "Metformin 500 mg (Immediately after food)",
                        "Multivitamin Supplement"
                    ],
                    foodsToAvoid: [
                        "Refined white sugar and flavored syrups",
                        "High-sugar packaged cereals",
                        "Deep-fried puris / bhature"
                    ],
                    hydrationTargetML: 500,
                    clinicalBenefit: "Slow-release complex carbs stabilize post-prandial glucose spike and prevent metformin-induced gastric upset.",
                    iconName: "cup.and.saucer.fill",
                    accentColorHex: "10B981"
                ),
                DietMealPlan(
                    mealTime: "Lunch",
                    optimalTime: "01:15 PM",
                    title: "Balanced Glycemic Thali (Quinoa & Dal)",
                    calories: 520,
                    glycemicIndex: "Low GI (42)",
                    recommendedFoods: [
                        "1 bowl Quinoa or steamed Brown Basmati Rice",
                        "Palak Dal or Yellow Moong Dal (rich in fiber)",
                        "Cucumber, tomato & mint salad with apple cider vinegar",
                        "Steamed French beans and carrot sabzi"
                    ],
                    medicinesToTakeWith: [
                        "Telmisartan 40 mg (Post-lunch BP maintenance)"
                    ],
                    foodsToAvoid: [
                        "Deep fried pakodas or papad with excess sodium",
                        "High-sodium pickles",
                        "Sugary carbonated sodas"
                    ],
                    hydrationTargetML: 600,
                    clinicalBenefit: "High dietary potassium and magnesium naturally complement Telmisartan for smooth vasodilation and arterial BP control.",
                    iconName: "fork.knife",
                    accentColorHex: "0284C7"
                ),
                DietMealPlan(
                    mealTime: "Evening Snack",
                    optimalTime: "05:00 PM",
                    title: "Antioxidant Green Infusion & Roasted Seeds",
                    calories: 160,
                    glycemicIndex: "Low GI (20)",
                    recommendedFoods: [
                        "Freshly brewed organic green tea or herbal tulsi tea",
                        "Roasted pumpkin and sunflower seeds (unsalted)",
                        "5-6 soaked almonds"
                    ],
                    medicinesToTakeWith: [
                        "Omega-3 Fish Oil (with healthy fats)"
                    ],
                    foodsToAvoid: [
                        "Refined flour biscuits / cream cookies",
                        "Sweetened chai with condensed milk"
                    ],
                    hydrationTargetML: 400,
                    clinicalBenefit: "Polyphenols reduce vascular oxidative stress while healthy fats optimize fat-soluble vitamin absorption.",
                    iconName: "leaf.fill",
                    accentColorHex: "F59E0B"
                ),
                DietMealPlan(
                    mealTime: "Dinner",
                    optimalTime: "08:00 PM",
                    title: "Light Anti-Reflux Steamed Bowl",
                    calories: 380,
                    glycemicIndex: "Low GI (28)",
                    recommendedFoods: [
                        "Grilled low-fat paneer or grilled tofu / chicken breast",
                        "Sautéed broccoli, zucchini, and bell peppers in olive oil",
                        "Warm clear vegetable broth with garlic and pepper"
                    ],
                    medicinesToTakeWith: [
                        "Pantoprazole 40 mg (30 mins before dinner if reflux)",
                        "Atorvastatin 20 mg (At bedtime for hepatic lipid regulation)"
                    ],
                    foodsToAvoid: [
                        "Heavy spicy gravies and excessive red chilli",
                        "Heavy dairy desserts or chocolate close to sleep",
                        "Late-night heavy carbs"
                    ],
                    hydrationTargetML: 400,
                    clinicalBenefit: "Light nocturnal digestion prevents GERD reflux and supports peak overnight HMG-CoA reductase lipid reduction.",
                    iconName: "moon.stars.fill",
                    accentColorHex: "8B5CF6"
                )
            ]
        }
        
        // 4. Initial Voice Assistant Interactions
        if voiceInteractions.isEmpty {
            voiceInteractions = [
                VoiceHealthInteraction(
                    userQuestion: "Can I take Paracetamol with Metformin?",
                    spokenAnswer: "Yes, standard Paracetamol and Metformin do not have direct severe drug-drug interactions. Ensure you stay well-hydrated and take Metformin with or immediately after food to avoid stomach upset.",
                    timestamp: now.addingTimeInterval(-3600),
                    category: "Drug Interaction",
                    isEmergencyWarning: false,
                    actionSuggestion: "Take Metformin with food"
                ),
                VoiceHealthInteraction(
                    userQuestion: "Are Jan Aushadhi generic medicines as effective as branded ones?",
                    spokenAnswer: "Yes! Pradhan Mantri Jan Aushadhi generic medicines undergo strict NABL-accredited laboratory testing and contain identical active pharmaceutical ingredients (API) with matching bioavailability and bioequivalence.",
                    timestamp: now.addingTimeInterval(-10800),
                    category: "Cost Saving",
                    isEmergencyWarning: false,
                    actionSuggestion: "View Generic Price Comparison"
                ),
                VoiceHealthInteraction(
                    userQuestion: "What should I do if I missed my morning BP dose?",
                    spokenAnswer: "If remembered within 4-6 hours, take your Telmisartan immediately. If it is already close to your next scheduled dose, skip the missed tablet and resume normal schedule. Never double up on BP pills.",
                    timestamp: now.addingTimeInterval(-86400),
                    category: "Missed Dose",
                    isEmergencyWarning: false,
                    actionSuggestion: "Log pill status in Today's Schedule"
                )
            ]
        }
    }
}

