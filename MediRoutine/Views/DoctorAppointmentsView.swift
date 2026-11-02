import SwiftUI

struct DoctorAppointmentsView: View {
    @EnvironmentObject var store: DataStore
    @Environment(\.colorScheme) var colorScheme
    
    @State private var selectedTab: Int = 0 // 0: Find Doctors, 1: My Appointments
    @State private var selectedSpecialty: String = "All"
    @State private var searchText: String = ""
    @State private var selectedDoctorForBooking: Doctor? = nil
    @State private var showingBookingSheet: Bool = false
    @State private var showingPassForAppointment: DoctorAppointment? = nil
    
    let specialties = ["All", "Cardiology", "Diabetology", "General Medicine", "Pediatrics", "Neurology", "Orthopedics"]
    
    var filteredDoctors: [Doctor] {
        store.doctors.filter { doc in
            let matchesSpecialty = selectedSpecialty == "All" || doc.specialty.localizedCaseInsensitiveContains(selectedSpecialty)
            let matchesSearch = searchText.isEmpty || doc.name.localizedCaseInsensitiveContains(searchText) || doc.hospital.localizedCaseInsensitiveContains(searchText)
            return matchesSpecialty && matchesSearch
        }
    }
    
    var body: some View {
        ZStack {
            (colorScheme == .dark ? AppTheme.screenBackgroundDark : AppTheme.screenBackgroundLight)
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Top Header
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Doctor Consultations")
                            .font(.system(size: 26, weight: .heavy, design: .rounded))
                            .foregroundColor(.primary)
                        Text("Book certified specialists & clinic visits")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    
                    Button(action: {
                        if let firstDoc = store.doctors.first {
                            selectedDoctorForBooking = firstDoc
                            showingBookingSheet = true
                        }
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: "plus")
                                .font(.system(size: 13, weight: .bold))
                            Text("Book")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(AppTheme.primaryRed))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 12)
                
                // Sub Navigation Tabs
                HStack(spacing: 8) {
                    TabPill(title: "Find Doctors", icon: "magnifyingglass", isSelected: selectedTab == 0) {
                        selectedTab = 0
                    }
                    
                    TabPill(title: "Bookings (\(store.appointments.count))", icon: "calendar.badge.clock", isSelected: selectedTab == 1) {
                        selectedTab = 1
                    }
                    
                    TabPill(title: "Vault (\(store.medicalDocuments.count))", icon: "folder.fill", isSelected: false) {
                        HapticManager.shared.impact(style: .light)
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                            store.selectedTab = 3
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
                
                if selectedTab == 0 {
                    // Search & Specialties
                    VStack(spacing: 10) {
                        // Search Bar
                        HStack(spacing: 10) {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(.secondary)
                            TextField("Search doctor, hospital, condition...", text: $searchText)
                                .font(.system(size: 14, weight: .medium, design: .rounded))
                            if !searchText.isEmpty {
                                Button(action: { searchText = "" }) {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(colorScheme == .dark ? Color(red: 22/255, green: 28/255, blue: 44/255) : Color.white)
                        )
                        .padding(.horizontal, 20)
                        
                        // Specialty Pills
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(specialties, id: \.self) { spec in
                                    Button(action: {
                                        selectedSpecialty = spec
                                        HapticManager.shared.impact(style: .light)
                                    }) {
                                        Text(spec)
                                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                                            .foregroundColor(selectedSpecialty == spec ? .white : .primary)
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 7)
                                            .background(
                                                Capsule()
                                                    .fill(selectedSpecialty == spec ? AppTheme.primaryRed : (colorScheme == .dark ? Color(red: 26/255, green: 34/255, blue: 52/255) : Color.white))
                                            )
                                    }
                                }
                            }
                            .padding(.horizontal, 20)
                        }
                    }
                    .padding(.bottom, 12)
                    
                    // Doctor List
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 14) {
                            ForEach(filteredDoctors) { doctor in
                                DoctorCardView(doctor: doctor) {
                                    selectedDoctorForBooking = doctor
                                    showingBookingSheet = true
                                    HapticManager.shared.impact(style: .medium)
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 120)
                    }
                } else {
                    // My Bookings
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 16) {
                            if store.appointments.isEmpty {
                                VStack(spacing: 14) {
                                    Image(systemName: "calendar.badge.exclamationmark")
                                        .font(.system(size: 44))
                                        .foregroundColor(.secondary.opacity(0.5))
                                    Text("No Appointments Booked Yet")
                                        .font(.system(size: 16, weight: .bold, design: .rounded))
                                    Text("Find a doctor and book an instant consultation with digital token pass.")
                                        .font(.system(size: 13, weight: .medium, design: .rounded))
                                        .foregroundColor(.secondary)
                                        .multilineTextAlignment(.center)
                                }
                                .padding(.top, 40)
                                .padding(.horizontal, 40)
                            } else {
                                ForEach(store.appointments) { appointment in
                                    AppointmentPassCard(appointment: appointment) {
                                        showingPassForAppointment = appointment
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                        .padding(.bottom, 120)
                    }
                }
            }
        }
        .sheet(item: $selectedDoctorForBooking) { doctor in
            BookDoctorModalView(doctor: doctor)
                .environmentObject(store)
        }
        .sheet(item: $showingPassForAppointment) { appointment in
            DigitalClinicPassView(appointment: appointment)
        }
    }
}

// MARK: - Doctor Card
struct DoctorCardView: View {
    @Environment(\.colorScheme) var colorScheme
    let doctor: Doctor
    let onBook: () -> Void
    
    var body: some View {
        VStack(spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                // Doctor Avatar
                ZStack {
                    Circle()
                        .fill(AppTheme.cyberCyan.opacity(0.15))
                        .frame(width: 58, height: 58)
                    
                    Image(systemName: doctor.avatarSystemName)
                        .font(.system(size: 28))
                        .foregroundColor(AppTheme.cyberCyan)
                }
                
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(doctor.name)
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundColor(.primary)
                        
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 14))
                            .foregroundColor(AppTheme.neonGreen)
                    }
                    
                    Text(doctor.specialty + " • " + doctor.degrees)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(AppTheme.primaryRed)
                    
                    Text(doctor.hospital)
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundColor(.secondary)
                    
                    HStack(spacing: 8) {
                        HStack(spacing: 3) {
                            Image(systemName: "star.fill")
                                .foregroundColor(.yellow)
                                .font(.system(size: 11))
                            Text(String(format: "%.1f", doctor.rating))
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                        }
                        
                        Text("•")
                            .foregroundColor(.secondary)
                        
                        Text("\(doctor.experienceYears) yrs exp")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundColor(.secondary)
                        
                        Text("•")
                            .foregroundColor(.secondary)
                        
                        Text(doctor.roomNumber)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(AppTheme.infoBlue)
                    }
                }
                
                Spacer()
            }
            
            // Live Waiting Room & Clinic Queue Status
            HStack(spacing: 6) {
                Image(systemName: "person.2.wave.2.fill")
                    .font(.system(size: 11))
                    .foregroundColor(AppTheme.alertOrange)
                Text("Live Queue: \(doctor.waitingQueueCount) in waiting room • ~\(doctor.avgWaitMinutes)m avg wait")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(.primary.opacity(0.85))
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(AppTheme.alertOrange.opacity(0.12))
            )
            
            // Realistic Slot Occupancy Strip
            HStack(spacing: 6) {
                HStack(spacing: 4) {
                    Circle().fill(AppTheme.neonGreen).frame(width: 5, height: 5)
                    Text("\(doctor.availableSlots.count) Open")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(AppTheme.neonGreen)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Capsule().fill(AppTheme.neonGreen.opacity(0.12)))
                
                HStack(spacing: 4) {
                    Circle().fill(Color.secondary).frame(width: 5, height: 5)
                    Text("\(doctor.filledSlots.count) Booked")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.secondary.opacity(0.12)))
                
                if !doctor.surgerySlots.isEmpty {
                    HStack(spacing: 3) {
                        Circle().fill(Color.orange).frame(width: 5, height: 5)
                        Text("\(doctor.surgerySlots.count) in OT")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundColor(.orange)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.orange.opacity(0.12)))
                }
                
                Spacer()
                
                Text("Next: \(doctor.availableSlots.first ?? "Tomorrow")")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(AppTheme.primaryRed)
            }
            
            Divider()
            
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("CONSULTATION FEE")
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .foregroundColor(.secondary)
                    Text(doctor.consultationFee)
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundColor(.primary)
                }
                
                Spacer()
                
                Button(action: onBook) {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar.badge.plus")
                            .font(.system(size: 14))
                        Text("Book Slot")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(AppTheme.heroRedGradient)
                    .cornerRadius(12)
                    .shadow(color: AppTheme.primaryRed.opacity(0.35), radius: 6, x: 0, y: 3)
                }
            }
        }
        .padding(16)
        .liquidGlass(cornerRadius: 18, elevation: 4)
    }
}

// MARK: - Appointment Pass Card
struct AppointmentPassCard: View {
    @Environment(\.colorScheme) var colorScheme
    let appointment: DoctorAppointment
    let onViewPass: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(AppTheme.neonGreen)
                        .frame(width: 8, height: 8)
                    Text(appointment.status.rawValue.uppercased())
                        .font(.system(size: 10, weight: .heavy, design: .monospaced))
                        .foregroundColor(AppTheme.neonGreen)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(AppTheme.neonGreen.opacity(0.12)))
                
                Spacer()
                
                Text(appointment.tokenNumber)
                    .font(.system(size: 13, weight: .heavy, design: .monospaced))
                    .foregroundColor(AppTheme.primaryRed)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(AppTheme.primaryRed.opacity(0.12)))
            }
            
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(AppTheme.primaryRed.opacity(0.12))
                        .frame(width: 48, height: 48)
                    Image(systemName: "stethoscope")
                        .font(.system(size: 22))
                        .foregroundColor(AppTheme.primaryRed)
                }
                
                VStack(alignment: .leading, spacing: 3) {
                    Text(appointment.doctor.name)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    Text("\(appointment.doctor.specialty) • \(appointment.doctor.hospital)")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.secondary)
                    Text("Patient: \(appointment.patientName)")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(AppTheme.cyberCyan)
                }
            }
            
            Divider()
            
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "calendar")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                    Text(appointment.formattedDate)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                }
                
                Spacer()
                
                HStack(spacing: 6) {
                    Image(systemName: "clock")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                    Text(appointment.timeSlot)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                }
            }
            .foregroundColor(.primary)
            
            Button(action: onViewPass) {
                HStack(spacing: 6) {
                    Image(systemName: "qrcode")
                        .font(.system(size: 15))
                    Text("View Digital Clinic Pass")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(AppTheme.heroRedGradient)
                .cornerRadius(12)
            }
        }
        .padding(16)
        .liquidGlass(cornerRadius: 18, accentColor: AppTheme.neonGreen, elevation: 4)
    }
}

// MARK: - Book Doctor Modal View
struct BookDoctorModalView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var store: DataStore
    let doctor: Doctor
    
    @State private var selectedPatientName: String = "Ayush"
    @State private var selectedDate: Date = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
    @State private var selectedSlot: String = "11:00 AM"
    @State private var reasonText: String = "Regular follow-up consultation"
    @State private var isVirtualConsult: Bool = false
    @State private var showingConfirmationAlert: Bool = false
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Doctor Profile")) {
                    HStack(spacing: 12) {
                        Image(systemName: doctor.avatarSystemName)
                            .font(.system(size: 30))
                            .foregroundColor(AppTheme.primaryRed)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(doctor.name).font(.system(size: 16, weight: .bold))
                            Text(doctor.specialty).font(.system(size: 13)).foregroundColor(AppTheme.primaryRed)
                            Text(doctor.hospital).font(.system(size: 12)).foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
                
                Section(header: Text("Patient Selection")) {
                    Picker("Patient", selection: $selectedPatientName) {
                        ForEach(store.familyMembers) { member in
                            Text("\(member.name) (\(member.relation))").tag(member.name)
                        }
                    }
                }
                
                Section(header: Text("Appointment & Slot Selection")) {
                    DatePicker("Consultation Date", selection: $selectedDate, in: Date()..., displayedComponents: .date)
                    
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Select Time Slot")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                            Spacer()
                            Text("🔴 Booked • 🟢 Open")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundColor(.secondary)
                        }
                        
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            // 1. Available Slots (Selectable)
                            ForEach(doctor.availableSlots, id: \.self) { slot in
                                Button(action: {
                                    selectedSlot = slot
                                    HapticManager.shared.impact(style: .light)
                                }) {
                                    VStack(spacing: 2) {
                                        HStack(spacing: 3) {
                                            Circle()
                                                .fill(selectedSlot == slot ? Color.white : AppTheme.neonGreen)
                                                .frame(width: 5, height: 5)
                                            Text(slot)
                                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                        }
                                        Text("Available")
                                            .font(.system(size: 8, weight: .semibold, design: .rounded))
                                            .opacity(0.8)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 7)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(selectedSlot == slot ? AppTheme.primaryRed : AppTheme.neonGreen.opacity(0.14))
                                    )
                                    .foregroundColor(selectedSlot == slot ? .white : AppTheme.neonGreen)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                            
                            // 2. Booked Slots (Disabled)
                            ForEach(doctor.filledSlots, id: \.self) { slot in
                                VStack(spacing: 2) {
                                    HStack(spacing: 3) {
                                        Circle().fill(Color.secondary.opacity(0.6)).frame(width: 5, height: 5)
                                        Text(slot)
                                            .font(.system(size: 10, weight: .medium, design: .rounded))
                                            .strikethrough()
                                    }
                                    Text("Booked")
                                        .font(.system(size: 8, weight: .bold, design: .rounded))
                                        .foregroundColor(Color.secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(Color.secondary.opacity(0.12))
                                )
                                .foregroundColor(.secondary)
                            }
                            
                            // 3. In Surgery / Rounds (Disabled)
                            ForEach(doctor.surgerySlots, id: \.self) { slot in
                                VStack(spacing: 2) {
                                    HStack(spacing: 3) {
                                        Circle().fill(Color.orange.opacity(0.7)).frame(width: 5, height: 5)
                                        Text(slot)
                                            .font(.system(size: 10, weight: .medium, design: .rounded))
                                            .strikethrough()
                                    }
                                    Text("In OT / Rounds")
                                        .font(.system(size: 8, weight: .bold, design: .rounded))
                                        .foregroundColor(Color.orange)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(Color.orange.opacity(0.12))
                                )
                                .foregroundColor(.secondary)
                            }
                            
                            // 4. Clinic Lunch Break (Disabled)
                            ForEach(doctor.breakSlots, id: \.self) { slot in
                                VStack(spacing: 2) {
                                    HStack(spacing: 3) {
                                        Circle().fill(Color.secondary.opacity(0.4)).frame(width: 5, height: 5)
                                        Text(slot)
                                            .font(.system(size: 10, weight: .medium, design: .rounded))
                                            .strikethrough()
                                    }
                                    Text("Lunch Break")
                                        .font(.system(size: 8, weight: .bold, design: .rounded))
                                        .foregroundColor(Color.secondary.opacity(0.8))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(Color.secondary.opacity(0.08))
                                )
                                .foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                    
                    Toggle("Video Tele-Consultation", isOn: $isVirtualConsult)
                    
                    TextField("Reason / Symptoms", text: $reasonText)
                }
                
                Section {
                    Button(action: {
                        bookAppointment()
                    }) {
                        HStack {
                            Spacer()
                            Text("Confirm Booking (\(doctor.consultationFee))")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            Spacer()
                        }
                        .frame(height: 48)
                        .background(AppTheme.heroRedGradient)
                        .cornerRadius(12)
                    }
                    .listRowInsets(EdgeInsets())
                }
            }
            .navigationTitle("Book Doctor")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
            .alert(isPresented: $showingConfirmationAlert) {
                Alert(
                    title: Text("Appointment Confirmed!"),
                    message: Text("Your slot with \(doctor.name) has been confirmed for \(selectedSlot). Digital token pass generated."),
                    dismissButton: .default(Text("OK"), action: {
                        dismiss()
                    })
                )
            }
        }
    }
    
    private func bookAppointment() {
        store.bookAppointment(
            doctor: doctor,
            slot: selectedSlot,
            reason: reasonText,
            patientName: selectedPatientName
        )
        showingConfirmationAlert = true
    }
}

// MARK: - Digital Clinic Pass Modal
struct DigitalClinicPassView: View {
    @Environment(\.dismiss) var dismiss
    let appointment: DoctorAppointment
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // Pass Card
                VStack(spacing: 16) {
                    // Header
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("CLINIC ENTRY PASS")
                                .font(.system(size: 11, weight: .heavy, design: .monospaced))
                                .foregroundColor(AppTheme.primaryRed)
                            Text(appointment.doctor.hospital)
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                        }
                        Spacer()
                        Text(appointment.tokenNumber)
                            .font(.system(size: 16, weight: .heavy, design: .monospaced))
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(AppTheme.primaryRed))
                    }
                    
                    Divider()
                    
                    // QR Code Simulation
                    ZStack {
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color.white)
                            .frame(width: 170, height: 170)
                            .shadow(color: Color.black.opacity(0.08), radius: 8, x: 0, y: 4)
                        
                        Image(systemName: "qrcode")
                            .resizable()
                            .interpolation(.none)
                            .scaledToFit()
                            .frame(width: 140, height: 140)
                            .foregroundColor(.black)
                    }
                    .padding(.vertical, 6)
                    
                    Text("Scan at clinic reception for priority check-in")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(.secondary)
                    
                    Divider()
                    
                    // Meta Details
                    VStack(spacing: 8) {
                        HStack {
                            Text("Doctor:").foregroundColor(.secondary).font(.system(size: 13))
                            Spacer()
                            Text(appointment.doctor.name).font(.system(size: 13, weight: .bold))
                        }
                        HStack {
                            Text("Patient:").foregroundColor(.secondary).font(.system(size: 13))
                            Spacer()
                            Text(appointment.patientName).font(.system(size: 13, weight: .bold))
                        }
                        HStack {
                            Text("Date & Slot:").foregroundColor(.secondary).font(.system(size: 13))
                            Spacer()
                            Text("\(appointment.formattedDate) • \(appointment.timeSlot)").font(.system(size: 13, weight: .bold))
                        }
                        HStack {
                            Text("Reason:").foregroundColor(.secondary).font(.system(size: 13))
                            Spacer()
                            Text(appointment.reasonForVisit).font(.system(size: 13, weight: .medium))
                        }
                    }
                }
                .padding(22)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(Color(UIColor.secondarySystemGroupedBackground))
                        .shadow(color: Color.black.opacity(0.12), radius: 14, x: 0, y: 6)
                )
                .padding(.horizontal, 24)
                
                Spacer()
            }
            .padding(.top, 20)
            .navigationTitle("Digital Pass")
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

// MARK: - Tab Pill Helper
struct TabPill: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: {
            HapticManager.shared.impact(style: .light)
            onTap()
        }) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13))
                Text(title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
            }
            .foregroundColor(isSelected ? .white : .primary)
            .frame(maxWidth: .infinity)
            .frame(height: 38)
            .background(
                Capsule()
                    .fill(isSelected ? AppTheme.primaryRed : Color.secondary.opacity(0.12))
            )
        }
    }
}
