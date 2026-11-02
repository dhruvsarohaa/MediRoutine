import SwiftUI

struct LanguageSelectionView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var store: DataStore
    @Environment(\.colorScheme) var colorScheme
    @State private var previewSpeakingLanguage: AppLanguage? = nil
    
    var body: some View {
        NavigationView {
            ZStack {
                (colorScheme == .dark ? AppTheme.screenBackgroundDark : AppTheme.screenBackgroundLight)
                    .ignoresSafeArea()
                
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        // Information Banner
                        HStack(spacing: 12) {
                            Image(systemName: "globe.asia.australia.fill")
                                .font(.system(size: 28))
                                .foregroundColor(AppTheme.primaryRed)
                            
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Indian Regional Languages")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                Text("Translate prescriptions, instructions, dose timings, and audio readings into your native mother tongue.")
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(AppTheme.primaryRed.opacity(0.08))
                                .overlay(RoundedRectangle(cornerRadius: 16).stroke(AppTheme.primaryRed.opacity(0.18), lineWidth: 1))
                        )
                        .padding(.horizontal, 20)
                        .padding(.top, 10)
                        
                        // Languages Grid / List
                        VStack(spacing: 10) {
                            ForEach(AppLanguage.allCases) { lang in
                                LanguageRowCard(
                                    language: lang,
                                    isSelected: store.currentLanguage == lang,
                                    onSelect: {
                                        store.currentLanguage = lang
                                        HapticManager.shared.notification(type: .success)
                                    },
                                    onListenSample: {
                                        let sample = "अपनी दवा समय पर लें, स्वस्थ रहें।"
                                        LanguageManager.shared.speak(text: sample, language: lang)
                                        previewSpeakingLanguage = lang
                                    }
                                )
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 30)
                    }
                }
            }
            .navigationTitle("Select Language")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        LanguageManager.shared.stopSpeaking()
                        dismiss()
                    }
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                }
            }
        }
    }
}

struct LanguageRowCard: View {
    @Environment(\.colorScheme) var colorScheme
    let language: AppLanguage
    let isSelected: Bool
    let onSelect: () -> Void
    let onListenSample: () -> Void
    
    var body: some View {
        HStack(spacing: 14) {
            Button(action: onSelect) {
                HStack(spacing: 14) {
                    // Script Badge
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(isSelected ? AppTheme.primaryRed : Color.secondary.opacity(0.12))
                            .frame(width: 44, height: 44)
                        
                        Text(language.shortLabel)
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundColor(isSelected ? .white : .primary)
                    }
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(language.rawValue)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.primary)
                        
                        Text("Code: \(language.code)")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 20))
                            .foregroundColor(AppTheme.primaryRed)
                    }
                }
            }
            .buttonStyle(PlainButtonStyle())
            
            // Audio Pronunciation Tester
            Button(action: onListenSample) {
                Image(systemName: "speaker.wave.2.circle.fill")
                    .font(.system(size: 24))
                    .foregroundColor(AppTheme.cyberCyan)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(colorScheme == .dark ? Color(red: 22/255, green: 28/255, blue: 44/255) : Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(isSelected ? AppTheme.primaryRed.opacity(0.5) : Color.clear, lineWidth: 1.5)
                )
                .shadow(color: Color.black.opacity(0.04), radius: 6, x: 0, y: 2)
        )
    }
}
