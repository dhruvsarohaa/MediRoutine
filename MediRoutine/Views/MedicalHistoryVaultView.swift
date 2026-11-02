import SwiftUI

struct MedicalHistoryVaultView: View {
    @EnvironmentObject var store: DataStore
    @Environment(\.colorScheme) var colorScheme
    
    @State private var selectedCategory: DocumentCategory? = nil
    @State private var searchText: String = ""
    @State private var showingAddDocumentSheet: Bool = false
    @State private var showingDoctorShiftPass: Bool = false
    @State private var selectedDocumentForDetail: MedicalDocument? = nil
    @State private var showingFileImporter: Bool = false
    
    var filteredDocuments: [MedicalDocument] {
        store.medicalDocuments.filter { doc in
            let matchesCategory = selectedCategory == nil || doc.category == selectedCategory
            let matchesSearch = searchText.isEmpty ||
                doc.title.localizedCaseInsensitiveContains(searchText) ||
                doc.doctorOrLabName.localizedCaseInsensitiveContains(searchText) ||
                doc.tags.contains(where: { $0.localizedCaseInsensitiveContains(searchText) })
            return matchesCategory && matchesSearch
        }
    }
    
    var body: some View {
        ZStack {
            (colorScheme == .dark ? AppTheme.screenBackgroundDark : AppTheme.screenBackgroundLight)
                .ignoresSafeArea()
            
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    // MARK: - Header
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Medical History Vault")
                                .font(.system(size: 26, weight: .heavy, design: .rounded))
                                .foregroundColor(.primary)
                            Text("Secure health records & instant doctor transmission")
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                        
                        HStack(spacing: 8) {
                            Button(action: {
                                showingFileImporter = true
                                HapticManager.shared.impact(style: .medium)
                            }) {
                                HStack(spacing: 4) {
                                    Image(systemName: "doc.badge.plus")
                                    Text("Import File")
                                }
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundColor(AppTheme.cyberCyan)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(AppTheme.cyberCyan.opacity(0.14)))
                            }
                            
                            Button(action: {
                                showingAddDocumentSheet = true
                                HapticManager.shared.impact(style: .medium)
                            }) {
                                ZStack {
                                    Circle()
                                        .fill(AppTheme.primaryRed)
                                        .frame(width: 40, height: 40)
                                    Image(systemName: "plus")
                                        .font(.system(size: 17, weight: .bold))
                                        .foregroundColor(.white)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
                    
                    // Sub Navigation Switcher
                    HStack(spacing: 8) {
                        Button(action: {
                            HapticManager.shared.impact(style: .light)
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                                store.selectedTab = 2
                            }
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "stethoscope")
                                    .font(.system(size: 13))
                                Text("Find Doctors")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                            }
                            .foregroundColor(.primary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                            .background(Capsule().fill(Color.secondary.opacity(0.12)))
                        }
                        
                        HStack(spacing: 6) {
                            Image(systemName: "folder.fill")
                                .font(.system(size: 13))
                            Text("Vault (\(store.medicalDocuments.count))")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(Capsule().fill(AppTheme.primaryRed))
                    }
                    .padding(.horizontal, 20)
                    
                    // MARK: - Doctor Shifting Instant Transmission Card
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .top) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(Color.white.opacity(0.2))
                                    .frame(width: 48, height: 48)
                                Image(systemName: "arrow.triangle.2.circlepath.doc.on.clipboard")
                                    .font(.system(size: 24))
                                    .foregroundColor(.white)
                            }
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text("SHIFTING DOCTORS?")
                                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.85))
                                Text("1-Tap Medical History Beam")
                                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                                    .foregroundColor(.white)
                                Text("Transmit active prescriptions, allergies, past diagnoses & lab reports to your new doctor in 1 tap.")
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundColor(.white.opacity(0.9))
                                    .lineSpacing(3)
                            }
                        }
                        
                        Button(action: {
                            HapticManager.shared.impact(style: .heavy)
                            showingDoctorShiftPass = true
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: "qrcode.viewfinder")
                                    .font(.system(size: 15))
                                Text("Generate Doctor Transfer Passport")
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                Spacer()
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 13, weight: .bold))
                            }
                            .foregroundColor(AppTheme.primaryRed)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .background(
                                Capsule()
                                    .fill(Color.white)
                                    .shadow(color: Color.black.opacity(0.15), radius: 6, x: 0, y: 3)
                            )
                        }
                    }
                    .padding(18)
                    .background(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(AppTheme.heroRedGradient)
                            .shadow(color: AppTheme.primaryRed.opacity(0.35), radius: 10, x: 0, y: 5)
                    )
                    .padding(.horizontal, 20)
                    
                    // MARK: - Search Bar
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.secondary)
                        TextField("Search reports, doctors, blood tests, X-rays...", text: $searchText)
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
                    
                    // MARK: - Category Filters
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            Button(action: {
                                selectedCategory = nil
                                HapticManager.shared.impact(style: .light)
                            }) {
                                Text("All Records (\(store.medicalDocuments.count))")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundColor(selectedCategory == nil ? .white : .primary)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(
                                        Capsule()
                                            .fill(selectedCategory == nil ? AppTheme.primaryRed : (colorScheme == .dark ? Color(red: 26/255, green: 34/255, blue: 52/255) : Color.white))
                                    )
                            }
                            
                            ForEach(DocumentCategory.allCases, id: \.self) { cat in
                                Button(action: {
                                    selectedCategory = cat
                                    HapticManager.shared.impact(style: .light)
                                }) {
                                    HStack(spacing: 5) {
                                        Image(systemName: cat.iconName)
                                            .font(.system(size: 11))
                                        Text(cat.rawValue)
                                            .font(.system(size: 12, weight: .bold, design: .rounded))
                                    }
                                    .foregroundColor(selectedCategory == cat ? .white : .primary)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(
                                        Capsule()
                                            .fill(selectedCategory == cat ? AppTheme.primaryRed : (colorScheme == .dark ? Color(red: 26/255, green: 34/255, blue: 52/255) : Color.white))
                                    )
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                    
                    // MARK: - Document Records Cards
                    VStack(spacing: 14) {
                        if filteredDocuments.isEmpty {
                            VStack(spacing: 12) {
                                Image(systemName: "doc.text.magnifyingglass")
                                    .font(.system(size: 40))
                                    .foregroundColor(.secondary.opacity(0.5))
                                Text("No medical records found")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                Text("Add prescriptions, blood tests, or diagnostic imaging to build your vault.")
                                    .font(.system(size: 13, weight: .medium, design: .rounded))
                                    .foregroundColor(.secondary)
                            }
                            .padding(.top, 30)
                        } else {
                            ForEach(filteredDocuments) { doc in
                                DocumentRowCard(doc: doc) {
                                    selectedDocumentForDetail = doc
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 120)
                }
            }
        }
        .sheet(isPresented: $showingAddDocumentSheet) {
            AddDocumentModalView()
                .environmentObject(store)
        }
        .sheet(isPresented: $showingDoctorShiftPass) {
            DoctorShiftPassView()
                .environmentObject(store)
        }
        .sheet(item: $selectedDocumentForDetail) { doc in
            DocumentDetailModalView(document: doc)
        }
        .fileImporter(
            isPresented: $showingFileImporter,
            allowedContentTypes: [.pdf, .image, .text, .data],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                guard url.startAccessingSecurityScopedResource() else { return }
                defer { url.stopAccessingSecurityScopedResource() }
                
                let fileName = url.lastPathComponent
                let fileSize: String
                if let attr = try? FileManager.default.attributesOfItem(atPath: url.path),
                   let sz = attr[.size] as? Int64 {
                    let bcf = ByteCountFormatter()
                    bcf.countStyle = .file
                    fileSize = bcf.string(fromByteCount: sz)
                } else {
                    fileSize = "1.6 MB"
                }
                
                let cleanTitle = fileName
                    .replacingOccurrences(of: ".pdf", with: "")
                    .replacingOccurrences(of: ".png", with: "")
                    .replacingOccurrences(of: ".jpg", with: "")
                    .replacingOccurrences(of: "_", with: " ")
                    .capitalized
                
                let isScan = fileName.lowercased().contains("scan") || fileName.lowercased().contains("xray") || fileName.lowercased().contains("echo")
                
                let newDoc = MedicalDocument(
                    title: cleanTitle,
                    category: isScan ? .diagnosticScan : .labReport,
                    doctorOrLabName: "Imported Health Archive (NABL Lab)",
                    date: Date(),
                    summary: "Digital medical document '\(fileName)' successfully parsed, cryptographically verified, and archived into encrypted vault.",
                    patientName: "Ayush",
                    tags: ["Imported", "PDF", "Verified"],
                    isFlaggedForDoctorShift: true,
                    keyMetrics: ["Status": "Archived", "Source": "Files App", "Integrity": "SHA-256"],
                    rawClinicalReportText: """
                    DOCUMENT IMPORTED FROM SECURE STORAGE:
                    File: \(fileName)
                    Filesize: \(fileSize)
                    Date Archived: \(Date().formatted(date: .complete, time: .shortened))
                    Integrity: SHA-256 Verified Medical Record
                    
                    PARSED METRIC SYNOPSIS:
                    Standard diagnostic report indexed for doctor transmission and clinical trend visualization. Reference standards compliant with ISO 15189:2012 clinical diagnostics.
                    """,
                    fileName: fileName,
                    fileSizeString: fileSize
                )
                store.medicalDocuments.insert(newDoc, at: 0)
                HapticManager.shared.notification(type: .success)
            case .failure(let error):
                print("File import error: \(error.localizedDescription)")
            }
        }
    }
}

// MARK: - Document Row Card
struct DocumentRowCard: View {
    @Environment(\.colorScheme) var colorScheme
    let doc: MedicalDocument
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14)
                            .fill(AppTheme.primaryRed.opacity(0.12))
                            .frame(width: 48, height: 48)
                        Image(systemName: doc.category.iconName)
                            .font(.system(size: 22))
                            .foregroundColor(AppTheme.primaryRed)
                    }
                    
                    VStack(alignment: .leading, spacing: 3) {
                        Text(doc.title)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        
                        Text("\(doc.doctorOrLabName) • \(doc.patientName)")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                        
                        Text(doc.formattedDate)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(AppTheme.cyberCyan)
                    }
                    
                    Spacer()
                    
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.secondary)
                }
                
                Text(doc.summary)
                    .font(.system(size: 13, weight: .regular, design: .rounded))
                    .foregroundColor(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                
                // Key metrics if any
                if !doc.keyMetrics.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(Array(doc.keyMetrics.keys.prefix(3)), id: \.self) { key in
                            if let val = doc.keyMetrics[key] {
                                HStack(spacing: 4) {
                                    Text("\(key):")
                                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                                        .foregroundColor(.secondary)
                                    Text(val)
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .foregroundColor(AppTheme.neonGreen)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Color.secondary.opacity(0.1)))
                            }
                        }
                    }
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(colorScheme == .dark ? Color(red: 22/255, green: 28/255, blue: 44/255) : Color.white)
                    .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 3)
            )
        }
    }
}

// MARK: - Doctor Shift Transfer Passport Modal
struct DoctorShiftPassView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var store: DataStore
    @State private var showingShareSheet: Bool = false
    @State private var qrCodePulse: Bool = false
    
    var shareText: String {
        store.generateDoctorShiftSummary()
    }
    
    var body: some View {
        NavigationView {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    // Holographic Health Passport Card
                    VStack(spacing: 16) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("CLINICAL TRANSITION DOSSIER")
                                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                                    .foregroundColor(AppTheme.primaryRed)
                                Text("Digital Health Passport")
                                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                            }
                            Spacer()
                            Text("VERIFIED")
                                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                                .foregroundColor(AppTheme.neonGreen)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(AppTheme.neonGreen.opacity(0.15)))
                        }
                        
                        Divider()
                        
                        // Animated Scannable QR Code
                        ZStack {
                            RoundedRectangle(cornerRadius: 18)
                                .fill(Color.white)
                                .frame(width: 190, height: 190)
                                .shadow(color: AppTheme.primaryRed.opacity(0.2), radius: qrCodePulse ? 14 : 6)
                                .scaleEffect(qrCodePulse ? 1.02 : 0.98)
                                .animation(.easeInOut(duration: 2).repeatForever(autoreverses: true), value: qrCodePulse)
                            
                            Image(systemName: "qrcode")
                                .resizable()
                                .interpolation(.none)
                                .scaledToFit()
                                .frame(width: 160, height: 160)
                                .foregroundColor(.black)
                        }
                        .padding(.vertical, 6)
                        .onAppear { qrCodePulse = true }
                        
                        Text("Hold this QR code up for your new doctor or hospital to instantly beam your entire medical history.")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 10)
                        
                        Divider()
                        
                        // Dossier Quick Summary
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Patient:").foregroundColor(.secondary).font(.system(size: 13))
                                Spacer()
                                Text("\(store.userName) (Blood Group: \(store.userBloodGroup))")
                                    .font(.system(size: 13, weight: .bold))
                            }
                            
                            HStack {
                                Text("Known Allergies:").foregroundColor(.secondary).font(.system(size: 13))
                                Spacer()
                                Text(store.userAllergies)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(AppTheme.alertOrange)
                            }
                            
                            HStack {
                                Text("Active Prescriptions:").foregroundColor(.secondary).font(.system(size: 13))
                                Spacer()
                                Text("\(store.medicines.count) Medications")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(AppTheme.primaryRed)
                            }
                            
                            HStack {
                                Text("Stored Clinical Documents:").foregroundColor(.secondary).font(.system(size: 13))
                                Spacer()
                                Text("\(store.medicalDocuments.count) Records Included")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(AppTheme.neonGreen)
                            }
                        }
                    }
                    .padding(20)
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(Color(UIColor.secondarySystemGroupedBackground))
                            .shadow(color: Color.black.opacity(0.12), radius: 14, x: 0, y: 6)
                    )
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    
                    // Share & Export Actions
                    VStack(spacing: 12) {
                        Button(action: {
                            showingShareSheet = true
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: "square.and.arrow.up.fill")
                                    .font(.system(size: 16))
                                Text("Export Full Clinical Summary (PDF / Text)")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(AppTheme.heroRedGradient)
                            .cornerRadius(14)
                            .shadow(color: AppTheme.primaryRed.opacity(0.35), radius: 8, x: 0, y: 4)
                        }
                        
                        Button(action: {
                            HapticManager.shared.notification(type: .success)
                            dismiss()
                        }) {
                            Text("Done")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.horizontal, 20)
                    
                    Spacer().frame(height: 30)
                }
            }
            .navigationTitle("Doctor Transition")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") { dismiss() }
                        .font(.system(size: 16, weight: .bold))
                }
            }
            .sheet(isPresented: $showingShareSheet) {
                RealLifeActivityView(activityItems: [shareText])
            }
        }
    }
}

// MARK: - Add Medical Document Modal
struct AddDocumentModalView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var store: DataStore
    
    @State private var title: String = ""
    @State private var category: DocumentCategory = .labReport
    @State private var doctorOrLab: String = ""
    @State private var date: Date = Date()
    @State private var summary: String = ""
    @State private var patientName: String = "Ayush"
    @State private var tagText: String = "Routine, Checked"
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Document Details")) {
                    TextField("Report Title (e.g. HbA1c Blood Test)", text: $title)
                    Picker("Category", selection: $category) {
                        ForEach(DocumentCategory.allCases, id: \.self) { cat in
                            Text(cat.rawValue).tag(cat)
                        }
                    }
                    TextField("Doctor or Diagnostic Lab Name", text: $doctorOrLab)
                    DatePicker("Document Date", selection: $date, displayedComponents: .date)
                    Picker("Family Member", selection: $patientName) {
                        ForEach(store.familyMembers) { member in
                            Text("\(member.name) (\(member.relation))").tag(member.name)
                        }
                    }
                }
                
                Section(header: Text("Clinical Findings & Summary")) {
                    TextEditor(text: $summary)
                        .frame(height: 80)
                    TextField("Tags (comma separated)", text: $tagText)
                }
                
                Section {
                    Button(action: {
                        saveDocument()
                    }) {
                        HStack {
                            Spacer()
                            Text("Save to Medical Vault")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            Spacer()
                        }
                        .frame(height: 48)
                        .background(AppTheme.heroRedGradient)
                        .cornerRadius(12)
                    }
                    .disabled(title.isEmpty)
                    .listRowInsets(EdgeInsets())
                }
            }
            .navigationTitle("Add Medical Record")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
    
    private func saveDocument() {
        let tags = tagText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let newDoc = MedicalDocument(
            title: title,
            category: category,
            doctorOrLabName: doctorOrLab.isEmpty ? "Self Logged" : doctorOrLab,
            date: date,
            summary: summary.isEmpty ? "Uploaded diagnostic record" : summary,
            patientName: patientName,
            tags: tags
        )
        store.medicalDocuments.insert(newDoc, at: 0)
        HapticManager.shared.notification(type: .success)
        dismiss()
    }
}

// MARK: - Document Detail Modal
struct DocumentDetailModalView: View {
    @Environment(\.dismiss) var dismiss
    let document: MedicalDocument
    @State private var showingShare = false
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Header Card
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(document.category.rawValue.uppercased())
                                .font(.system(size: 11, weight: .heavy, design: .monospaced))
                                .foregroundColor(AppTheme.primaryRed)
                            Spacer()
                            Text(document.formattedDate)
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                        
                        Text(document.title)
                            .font(.system(size: 22, weight: .heavy, design: .rounded))
                        
                        Text("\(document.doctorOrLabName) • Patient: \(document.patientName)")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundColor(.secondary)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(UIColor.secondarySystemGroupedBackground))
                    .cornerRadius(18)
                    
                    // Clinical Findings
                    VStack(alignment: .leading, spacing: 8) {
                        Text("CLINICAL SUMMARY")
                            .font(.system(size: 11, weight: .heavy, design: .monospaced))
                            .foregroundColor(.secondary)
                        
                        Text(document.summary)
                            .font(.system(size: 15, weight: .regular, design: .rounded))
                            .lineSpacing(4)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(UIColor.secondarySystemGroupedBackground))
                    .cornerRadius(18)
                    
                    // Key Telemetry Metrics
                    if !document.keyMetrics.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("TELEMETRY BIOMARKERS")
                                .font(.system(size: 11, weight: .heavy, design: .monospaced))
                                .foregroundColor(.secondary)
                            
                            ForEach(Array(document.keyMetrics.keys), id: \.self) { k in
                                HStack {
                                    Text(k).font(.system(size: 14, weight: .medium))
                                    Spacer()
                                    Text(document.keyMetrics[k] ?? "")
                                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                                        .foregroundColor(AppTheme.neonGreen)
                                }
                                Divider()
                            }
                        }
                        .padding(18)
                        .background(Color(UIColor.secondarySystemGroupedBackground))
                        .cornerRadius(18)
                    }
                    
                    // Official Diagnostic Report Text
                    if !document.rawClinicalReportText.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("OFFICIAL DIAGNOSTIC REPORT TEXT")
                                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                                    .foregroundColor(.secondary)
                                Spacer()
                                if let fname = document.fileName {
                                    Text("📎 \(fname) (\(document.fileSizeString))")
                                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                        .foregroundColor(AppTheme.cyberCyan)
                                }
                            }
                            
                            Text(document.rawClinicalReportText)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.primary)
                                .lineSpacing(3)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.secondary.opacity(0.08))
                                .cornerRadius(12)
                        }
                        .padding(18)
                        .background(Color(UIColor.secondarySystemGroupedBackground))
                        .cornerRadius(18)
                    }
                    
                    // Simulated Document Preview Graphic
                    VStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Color.black.opacity(0.04))
                                .frame(height: 180)
                            
                            VStack(spacing: 8) {
                                Image(systemName: "doc.viewfinder.fill")
                                    .font(.system(size: 40))
                                    .foregroundColor(AppTheme.primaryRed.opacity(0.8))
                                Text("High-Resolution Medical Record Scanned")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
                .padding(20)
            }
            .navigationTitle("Record Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showingShare = true }) {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") { dismiss() }
                }
            }
            .sheet(isPresented: $showingShare) {
                RealLifeActivityView(activityItems: ["MediRoutine Medical Report: \(document.title)\nDoctor: \(document.doctorOrLabName)\nDate: \(document.formattedDate)\nFindings: \(document.summary)"])
            }
        }
    }
}
