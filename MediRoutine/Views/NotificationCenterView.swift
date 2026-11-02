import SwiftUI

struct NotificationCenterView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var store: DataStore
    @Environment(\.colorScheme) var colorScheme
    
    @State private var selectedFilter: NotificationFilter = .all
    @State private var showingAddTestAlertSheet: Bool = false
    @State private var showingRefillInventorySheet: Bool = false
    @State private var refillSuccessMessage: String? = nil
    
    enum NotificationFilter: String, CaseIterable {
        case all = "All Alerts"
        case lowStock = "Low Stock"
        case expiry = "Expiring Soon"
        case appointments = "Doctor"
    }
    
    var filteredNotifications: [AppNotification] {
        switch selectedFilter {
        case .all:
            return store.notifications
        case .lowStock:
            return store.notifications.filter { $0.type == .lowStock }
        case .expiry:
            return store.notifications.filter { $0.type == .expiryAlert }
        case .appointments:
            return store.notifications.filter { $0.type == .doctorAppointment }
        }
    }
    
    var body: some View {
        NavigationView {
            ZStack {
                (colorScheme == .dark ? AppTheme.screenBackgroundDark : AppTheme.screenBackgroundLight)
                    .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // Quick Action Bar
                    HStack {
                        // Quick Refill Stock Inventory Button
                        Button(action: {
                            showingRefillInventorySheet = true
                            HapticManager.shared.impact(style: .medium)
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "plus.circle.fill")
                                    .foregroundColor(AppTheme.neonGreen)
                                Text("Refill Medicine Stock")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundColor(.primary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(colorScheme == .dark ? Color(red: 24/255, green: 32/255, blue: 50/255) : Color.white)
                                    .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 2)
                            )
                        }
                        
                        Spacer()
                        
                        // Add Test Notification for Demo/Judges
                        Button(action: {
                            HapticManager.shared.impact(style: .medium)
                            let nextPending = store.todaySchedule.first(where: { !$0.isTaken })
                            let medName = nextPending?.medicineName ?? "Metformin 500 mg"
                            let doseInfo = nextPending?.doseDescription ?? "1 tablet after breakfast"
                            let doseId = nextPending?.id ?? UUID()
                            let medId = nextPending?.medicineId ?? UUID()
                            
                            NotificationManager.shared.sendImmediateDoseAlert(
                                medicineName: medName,
                                doseInfo: doseInfo,
                                doseId: doseId,
                                medicineId: medId,
                                delaySeconds: 2.5
                            )
                            refillSuccessMessage = "🔔 Live Notification fired in 2s with 'Take' & 'Skip' buttons!"
                        }) {
                            HStack(spacing: 5) {
                                Image(systemName: "bell.badge.waveform.fill")
                                    .foregroundColor(AppTheme.primaryRed)
                                Text("Fire Real Notification (2s)")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundColor(AppTheme.primaryRed)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(AppTheme.primaryRed.opacity(0.12)))
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                    
                    // Filter Pills
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(NotificationFilter.allCases, id: \.self) { filter in
                                Button(action: {
                                    selectedFilter = filter
                                    HapticManager.shared.impact(style: .light)
                                }) {
                                    Text(filter.rawValue)
                                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .foregroundColor(selectedFilter == filter ? .white : .primary)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 7)
                                        .background(
                                            Capsule()
                                                .fill(selectedFilter == filter ? AppTheme.primaryRed : (colorScheme == .dark ? Color(red: 26/255, green: 34/255, blue: 52/255) : Color.white))
                                        )
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                    .padding(.bottom, 12)
                    
                    // Notification List
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 12) {
                            if filteredNotifications.isEmpty {
                                VStack(spacing: 12) {
                                    Image(systemName: "bell.slash")
                                        .font(.system(size: 40))
                                        .foregroundColor(.secondary.opacity(0.5))
                                    Text("No Alerts in this Category")
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                    Text("All your medications, refill triggers, and clinical updates are up to date.")
                                        .font(.system(size: 13, weight: .medium, design: .rounded))
                                        .foregroundColor(.secondary)
                                        .multilineTextAlignment(.center)
                                }
                                .padding(.top, 40)
                                .padding(.horizontal, 30)
                            } else {
                                ForEach(filteredNotifications) { notif in
                                    NotificationCardRow(
                                        notification: notif,
                                        onRefillTap: { medId in
                                            store.refillMedicine(medicineId: medId, amount: 30)
                                            // Mark notification read
                                            if let idx = store.notifications.firstIndex(where: { $0.id == notif.id }) {
                                                store.notifications[idx].isRead = true
                                            }
                                            refillSuccessMessage = "Successfully added 30 pills to stock!"
                                        },
                                        onDismiss: {
                                            store.notifications.removeAll(where: { $0.id == notif.id })
                                            HapticManager.shared.impact(style: .light)
                                        }
                                    )
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 40)
                    }
                }
            }
            .navigationTitle("Notification Center")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if !store.notifications.isEmpty {
                        Button("Clear All") {
                            store.notifications.removeAll()
                            store.unreadNotificationsCount = 0
                            HapticManager.shared.impact(style: .medium)
                        }
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundColor(.secondary)
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        store.unreadNotificationsCount = 0
                        dismiss()
                    }
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                }
            }
            .sheet(isPresented: $showingAddTestAlertSheet) {
                AddManualNotificationModalView()
                    .environmentObject(store)
            }
            .sheet(isPresented: $showingRefillInventorySheet) {
                RefillInventorySheetView()
                    .environmentObject(store)
            }
            .alert(item: Binding<AlertMessage?>(
                get: { refillSuccessMessage.map { AlertMessage(text: $0) } },
                set: { _ in refillSuccessMessage = nil }
            )) { msg in
                Alert(
                    title: Text("Stock Updated"),
                    message: Text(msg.text),
                    dismissButton: .default(Text("OK"))
                )
            }
        }
    }
}

struct AlertMessage: Identifiable {
    var id: String { text }
    let text: String
}

// MARK: - Notification Card Row
struct NotificationCardRow: View {
    @Environment(\.colorScheme) var colorScheme
    let notification: AppNotification
    let onRefillTap: (UUID) -> Void
    let onDismiss: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                // Type Icon
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(hex: notification.type.iconColorHex).opacity(0.15))
                        .frame(width: 44, height: 44)
                    Image(systemName: notification.type.iconName)
                        .font(.system(size: 20))
                        .foregroundColor(Color(hex: notification.type.iconColorHex))
                }
                
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(notification.title)
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(.primary)
                        
                        Spacer()
                        
                        Text(notification.timeAgoString)
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                    
                    Text(notification.message)
                        .font(.system(size: 13, weight: .regular, design: .rounded))
                        .foregroundColor(.secondary)
                        .lineSpacing(2)
                }
            }
            
            // In-Card Action Buttons
            HStack {
                if notification.type == .lowStock, let medId = notification.relatedMedicineId {
                    Button(action: {
                        onRefillTap(medId)
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: "plus.circle.fill")
                            Text("1-Tap Quick Refill (+30 Pills)")
                        }
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(AppTheme.neonGreen))
                    }
                } else if notification.type == .expiryAlert, let medId = notification.relatedMedicineId {
                    Button(action: {
                        onRefillTap(medId)
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                            Text("Reorder Fresh Batch")
                        }
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(AppTheme.alertOrange))
                    }
                }
                
                Spacer()
                
                Button(action: onDismiss) {
                    Text("Dismiss")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(14)
        .liquidGlass(cornerRadius: 16, accentColor: notification.type == .lowStock ? AppTheme.alertOrange : (notification.type == .expiryAlert ? AppTheme.primaryRed : Color.clear), elevation: 4)
    }
}

// MARK: - Refill Stock Inventory Sheet
struct RefillInventorySheetView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var store: DataStore
    @State private var refillAmounts: [UUID: Int] = [:]
    
    var body: some View {
        NavigationView {
            List {
                Section(header: Text("Active Medicines Inventory")) {
                    ForEach(store.medicines) { med in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(med.name)
                                        .font(.system(size: 16, weight: .bold, design: .rounded))
                                    Text("\(med.dosage) • \(med.assignedMemberName)")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(.secondary)
                                }
                                
                                Spacer()
                                
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text("\(med.stockCount) pills left")
                                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                                        .foregroundColor(med.isLowStock ? AppTheme.alertOrange : AppTheme.neonGreen)
                                    
                                    Text(med.expiryStatusString)
                                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                        .foregroundColor(med.isExpiringSoon ? AppTheme.primaryRed : .secondary)
                                }
                            }
                            
                            HStack {
                                Text("Batch: \(med.batchNumber)")
                                    .font(.system(size: 11, weight: .regular, design: .monospaced))
                                    .foregroundColor(.secondary)
                                
                                Spacer()
                                
                                Button(action: {
                                    store.refillMedicine(medicineId: med.id, amount: 30)
                                    // Update expiry by 6 months if expiring
                                    if let idx = store.medicines.firstIndex(where: { $0.id == med.id }) {
                                        store.medicines[idx].expiryDate = Calendar.current.date(byAdding: .month, value: 6, to: Date()) ?? Date()
                                    }
                                    HapticManager.shared.notification(type: .success)
                                }) {
                                    Text("+30 Refill")
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Capsule().fill(AppTheme.primaryRed))
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Refill Stock")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(.system(size: 16, weight: .bold))
                }
            }
        }
    }
}

// MARK: - Add Manual Test Alert Modal
struct AddManualNotificationModalView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var store: DataStore
    
    @State private var alertTitle: String = "Metformin Stock Low"
    @State private var alertMessage: String = "Only 4 tablets remaining in your medicine kit. Please refill soon."
    @State private var alertType: NotificationType = .lowStock
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Quick Presets for Live Testing")) {
                    Button("Preset: Low Stock Alert") {
                        alertTitle = "Metformin Stock Critical"
                        alertMessage = "Metformin 500mg has only 4 pills remaining. Refill threshold reached."
                        alertType = .lowStock
                    }
                    
                    Button("Preset: Medicine Expiry Alert") {
                        alertTitle = "Augmentin Expiry in 6 Days"
                        alertMessage = "Antibiotic batch MR-8204 expires on next Monday. Please discard safely."
                        alertType = .expiryAlert
                    }
                    
                    Button("Preset: Doctor Appointment Alert") {
                        alertTitle = "Doctor Appointment Tomorrow"
                        alertMessage = "Dr. Rajesh K. Sharma consultation at Fortis at 11:00 AM. Token #CARD-04."
                        alertType = .doctorAppointment
                    }
                }
                
                Section(header: Text("Custom Alert Content")) {
                    TextField("Alert Title", text: $alertTitle)
                    TextField("Message", text: $alertMessage)
                    Picker("Alert Type", selection: $alertType) {
                        Text("Low Stock").tag(NotificationType.lowStock)
                        Text("Expiring Medicine").tag(NotificationType.expiryAlert)
                        Text("Doctor Appointment").tag(NotificationType.doctorAppointment)
                        Text("Dose Reminder").tag(NotificationType.doseReminder)
                        Text("Health Alert").tag(NotificationType.healthAlert)
                    }
                }
                
                Section {
                    Button(action: {
                        let notif = AppNotification(
                            title: alertTitle,
                            message: alertMessage,
                            type: alertType,
                            relatedMedicineId: store.medicines.first?.id
                        )
                        store.notifications.insert(notif, at: 0)
                        store.unreadNotificationsCount += 1
                        HapticManager.shared.notification(type: .success)
                        dismiss()
                    }) {
                        HStack {
                            Spacer()
                            Text("Post Live Notification")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            Spacer()
                        }
                        .frame(height: 48)
                        .background(AppTheme.heroRedGradient)
                        .cornerRadius(12)
                    }
                    .disabled(alertTitle.isEmpty)
                    .listRowInsets(EdgeInsets())
                }
            }
            .navigationTitle("Add Test Notification")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
