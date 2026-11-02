import Foundation
import UserNotifications
import UIKit

class NotificationManager: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationManager()
    
    @Published var isPermissionGranted = false
    @Published var lastReceivedAction: String = ""
    @Published var lastNotificationFiredTime: Date? = nil
    
    static let categoryIdentifier = "MEDICINE_REMINDER"
    static let takenActionIdentifier = "TAKEN_ACTION"
    static let skipActionIdentifier = "SKIP_ACTION"
    
    override private init() {
        super.init()
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        registerNotificationCategories()
        checkPermission()
    }
    
    // MARK: - Register Interactive Notification Actions (Take / Skip)
    func registerNotificationCategories() {
        let takenAction = UNNotificationAction(
            identifier: NotificationManager.takenActionIdentifier,
            title: "✓ Mark as Taken",
            options: [.foreground]
        )
        
        let skipAction = UNNotificationAction(
            identifier: NotificationManager.skipActionIdentifier,
            title: "✕ Skip Dose",
            options: [.destructive]
        )
        
        let medicineCategory = UNNotificationCategory(
            identifier: NotificationManager.categoryIdentifier,
            actions: [takenAction, skipAction],
            intentIdentifiers: [],
            hiddenPreviewsBodyPlaceholder: "Medicine Dose Reminder",
            options: [.customDismissAction]
        )
        
        UNUserNotificationCenter.current().setNotificationCategories([medicineCategory])
    }
    
    // MARK: - Permission Checking & Requesting
    func checkPermission() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                self.isPermissionGranted = (settings.authorizationStatus == .authorized)
            }
        }
    }
    
    func requestPermission(completion: ((Bool) -> Void)? = nil) {
        let center = UNUserNotificationCenter.current()
        // No .provisional: provisional authorization delivers notifications quietly (no sound, no banner).
        center.requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            DispatchQueue.main.async {
                self.isPermissionGranted = granted
                if granted {
                    self.registerNotificationCategories()
                }
                completion?(granted)
            }
        }
    }
    
    // MARK: - Immediate Live Test Notification (Fires in 3 Seconds)
    func sendImmediateDoseAlert(
        medicineName: String = "Metformin 500 mg",
        doseInfo: String = "1 tablet after breakfast",
        doseId: UUID = UUID(),
        medicineId: UUID = UUID(),
        delaySeconds: TimeInterval = 3
    ) {
        requestPermission { [weak self] granted in
            guard let self = self else { return }
            
            let content = UNMutableNotificationContent()
            content.title = "💊 Medicine Due Now: \(medicineName)"
            content.subtitle = "Scheduled for \(doseInfo)"
            content.body = "Please take your prescribed dose on time to maintain optimal therapeutic blood levels. Tap below to confirm or skip."
            content.sound = .default
            content.badge = 1
            content.categoryIdentifier = NotificationManager.categoryIdentifier
            content.userInfo = [
                "doseId": doseId.uuidString,
                "medicineId": medicineId.uuidString,
                "medicineName": medicineName,
                "doseInfo": doseInfo
            ]
            
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(delaySeconds, 1), repeats: false)
            let requestIdentifier = "test_dose_\(UUID().uuidString)"
            let request = UNNotificationRequest(identifier: requestIdentifier, content: content, trigger: trigger)
            
            UNUserNotificationCenter.current().add(request) { error in
                if let error = error {
                    print("Error scheduling local notification: \(error.localizedDescription)")
                } else {
                    DispatchQueue.main.async {
                        self.lastNotificationFiredTime = Date()
                    }
                }
            }
        }
    }
    
    // MARK: - Schedule Real Notification for Scheduled Dose
    func scheduleDoseNotification(for dose: ScheduledDose, medicine: Medicine) {
        guard !dose.isTaken else { return }
        
        let content = UNMutableNotificationContent()
        content.title = "💊 Time for your \(medicine.name) (\(medicine.dosage))"
        content.subtitle = "\(dose.timeString) • \(dose.doseDescription)"
        content.body = "Routine adherence protects your vital health. Take with water."
        content.sound = .default
        content.badge = 1
        content.categoryIdentifier = NotificationManager.categoryIdentifier
        content.userInfo = [
            "doseId": dose.id.uuidString,
            "medicineId": medicine.id.uuidString,
            "medicineName": medicine.name,
            "doseInfo": dose.doseDescription
        ]
        
        let cal = Calendar.current
        let components = cal.dateComponents([.hour, .minute], from: dose.scheduledTime)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        
        let identifier = "dose_\(dose.id.uuidString)"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }
    
    // MARK: - Legacy / Generic Medicine Reminder
    func scheduleMedicineReminder(medicineName: String, doseInfo: String, time: Date) {
        let content = UNMutableNotificationContent()
        content.title = "💊 Time for your \(medicineName)"
        content.subtitle = doseInfo
        content.body = "Routine adherence protects your vital health. Take with water."
        content.sound = .default
        content.badge = 1
        content.categoryIdentifier = NotificationManager.categoryIdentifier
        content.userInfo = [
            "medicineName": medicineName,
            "doseInfo": doseInfo
        ]
        
        let cal = Calendar.current
        let components = cal.dateComponents([.hour, .minute], from: time)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }
    
    func scheduleAllUpcomingDoses(schedule: [ScheduledDose], medicines: [Medicine]) {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        
        for dose in schedule where !dose.isTaken {
            if let med = medicines.first(where: { $0.id == dose.medicineId }) {
                scheduleDoseNotification(for: dose, medicine: med)
            }
        }
    }
    
    // MARK: - UNUserNotificationCenterDelegate: Show Banner While In-App Foreground
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Show the banner and update the badge while the app is active. The sound is played by the app itself
        // (a chime plus a spoken reminder), because the system sound doesn't play reliably in the Simulator.
        let content = notification.request.content
        var spokenText: String? = nil
        if content.categoryIdentifier == NotificationManager.categoryIdentifier,
           let medicineName = content.userInfo["medicineName"] as? String {
            spokenText = "Medicine reminder. Time to take \(medicineName)."
        }
        DispatchQueue.main.async {
            AlertSoundPlayer.shared.playAlert(spokenText: spokenText)
        }
        completionHandler([.banner, .badge, .list])
    }
    
    // MARK: - UNUserNotificationCenterDelegate: Handle "Take Dose" and "Skip" Actions
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        let doseIdString = userInfo["doseId"] as? String ?? ""
        let medicineName = userInfo["medicineName"] as? String ?? "Medicine"
        let actionIdentifier = response.actionIdentifier
        
        DispatchQueue.main.async {
            self.lastReceivedAction = actionIdentifier
            
            // Forward action to DataStore to manipulate state
            if let store = DataStore.shared {
                if actionIdentifier == NotificationManager.takenActionIdentifier {
                    store.handleNotificationDoseAction(doseIdString: doseIdString, action: .taken, medicineName: medicineName)
                } else if actionIdentifier == NotificationManager.skipActionIdentifier {
                    store.handleNotificationDoseAction(doseIdString: doseIdString, action: .skipped, medicineName: medicineName)
                } else if actionIdentifier == UNNotificationDefaultActionIdentifier {
                    // User tapped notification body: navigate to schedule tab
                    store.selectedTab = 1
                }
            }
        }
        
        completionHandler()
    }
}
