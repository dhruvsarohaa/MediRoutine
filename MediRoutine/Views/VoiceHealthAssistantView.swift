import SwiftUI

struct VoiceHealthAssistantView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var store: DataStore
    @Environment(\.colorScheme) var colorScheme
    
    @State private var engine = VoiceAssistantEngine()
    @State private var spokenText: String = ""
    @State private var waveAnimationPhase: CGFloat = 0.0
    
    private var isListening: Bool { engine.isListening }
    
    /// One-line status under the waveform (live transcript, progress, or error).
    private var statusText: String? {
        switch engine.state {
        case .idle: return nil
        case .listening: return engine.transcript.isEmpty ? "Listening to your voice... Speak clearly" : engine.transcript
        case .transcribing: return "Understanding your question..."
        case .thinking: return "Thinking..."
        case .speaking: return "Speaking... tap the mic to stop"
        case .failed(let message): return message
        }
    }
    
    let suggestedQuestions: [String] = [
        "Can I take Paracetamol with Metformin?",
        "Are Jan Aushadhi generic medicines safe?",
        "What should I do if I missed my morning BP dose?",
        "How do I file a cashless insurance claim?",
        "What should I eat to avoid acid reflux with my pills?"
    ]
    
    var body: some View {
        NavigationView {
            ZStack {
                (colorScheme == .dark ? AppTheme.screenBackgroundDark : Color(red: 245/255, green: 247/255, blue: 252/255))
                    .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // MARK: - Voice Chat & Consultation History
                    ScrollViewReader { scrollProxy in
                        ScrollView(.vertical, showsIndicators: false) {
                            VStack(spacing: 16) {
                                // AI Voice Assistant Welcome Card
                                VStack(spacing: 10) {
                                    ZStack {
                                        Circle()
                                            .fill(AppTheme.quantumPurple.opacity(0.18))
                                            .frame(width: 56, height: 56)
                                        Image(systemName: "waveform.badge.mic")
                                            .font(.system(size: 26))
                                            .foregroundColor(AppTheme.quantumPurple)
                                    }
                                    
                                    Text("MediRoutine Voice AI")
                                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                                        .foregroundColor(.primary)
                                    
                                    Text("Ask any clinical question regarding your prescribed medicines, drug interactions, diet guidelines, or insurance approvals.")
                                        .font(.system(size: 12, design: .rounded))
                                        .foregroundColor(.secondary)
                                        .multilineTextAlignment(.center)
                                        .padding(.horizontal, 20)
                                }
                                .padding(.top, 16)
                                .padding(.bottom, 8)
                                
                                // Suggested Quick Questions Carousel
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("FREQUENT VOICE QUESTIONS")
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .foregroundColor(.secondary)
                                        .padding(.horizontal, 16)
                                    
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 8) {
                                            ForEach(suggestedQuestions, id: \.self) { question in
                                                Button(action: {
                                                    submitVoiceQuery(question)
                                                }) {
                                                    HStack(spacing: 6) {
                                                        Image(systemName: "mic.fill")
                                                            .font(.system(size: 10))
                                                            .foregroundColor(AppTheme.quantumPurple)
                                                        Text(question)
                                                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                                                            .foregroundColor(.primary)
                                                    }
                                                    .padding(.horizontal, 12)
                                                    .padding(.vertical, 7)
                                                    .background(Capsule().fill(Color.secondary.opacity(0.12)))
                                                    .overlay(Capsule().stroke(AppTheme.quantumPurple.opacity(0.3), lineWidth: 0.8))
                                                }
                                                .buttonStyle(PlainButtonStyle())
                                            }
                                        }
                                        .padding(.horizontal, 16)
                                    }
                                }
                                
                                // History of Voice Q&A Cards
                                // Oldest first, newest at the bottom (like a chat)
                                ForEach(chronologicalInteractions) { item in
                                    VoiceInteractionBubbleView(interaction: item)
                                        .id(item.id)
                                        .padding(.horizontal, 16)
                                }
                            }
                            .padding(.bottom, 20)
                        }
                        .onAppear { scrollToLatest(scrollProxy, animated: false) }
                        .onChange(of: store.voiceInteractions.count) { _, _ in
                            scrollToLatest(scrollProxy, animated: true)
                        }
                    }
                    
                    Divider()
                    
                    // MARK: - Animated Voice Mic Wave Control Area
                    VStack(spacing: 12) {
                        if isListening {
                            // Active Speech Audio Waveform Visualizer
                            HStack(spacing: 4) {
                                ForEach(0..<18) { index in
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(
                                            LinearGradient(
                                                colors: [AppTheme.quantumPurple, AppTheme.cyberCyan],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .frame(
                                            width: 4,
                                            height: CGFloat.random(in: 10...42) * (isListening ? 1.0 : 0.2)
                                        )
                                        .animation(.easeInOut(duration: 0.15).repeatForever(autoreverses: true), value: isListening)
                                }
                            }
                            .frame(height: 48)
                            
                        }
                        
                        if let statusText {
                            Text(statusText)
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundColor(engine.errorMessage != nil ? AppTheme.primaryRed : AppTheme.quantumPurple)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 16)
                        }
                        
                        HStack(spacing: 12) {
                            // Text Input fallback
                            HStack(spacing: 8) {
                                Image(systemName: "keyboard")
                                    .foregroundColor(.secondary)
                                TextField("Or type your medical question...", text: $spokenText)
                                    .font(.system(size: 13, design: .rounded))
                                    .onSubmit {
                                        if !spokenText.trimmingCharacters(in: .whitespaces).isEmpty {
                                            submitVoiceQuery(spokenText)
                                            spokenText = ""
                                        }
                                    }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .liquidGlass(cornerRadius: 12, elevation: 1)
                            
                            // Glowing Microphone Button
                            Button(action: toggleVoiceListening) {
                                ZStack {
                                    Circle()
                                        .fill(isListening ? AppTheme.primaryRed : AppTheme.quantumPurple)
                                        .frame(width: 48, height: 48)
                                        .shadow(color: (isListening ? AppTheme.primaryRed : AppTheme.quantumPurple).opacity(0.4), radius: 6, x: 0, y: 3)
                                    
                                    Image(systemName: isListening ? "stop.fill" : "mic.fill")
                                        .font(.system(size: 20, weight: .bold))
                                        .foregroundColor(.white)
                                }
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        .padding(.horizontal, 16)
                    }
                    .padding(.vertical, 12)
                    .background(colorScheme == .dark ? Color.black.opacity(0.4) : Color.white)
                }
            }
            .onAppear {
                engine.language = store.currentLanguage
                engine.onInteraction = { interaction in
                    store.voiceInteractions.insert(interaction, at: 0)
                    HapticManager.shared.notification(type: interaction.isEmergencyWarning ? .error : .success)
                }
            }
            .onChange(of: store.currentLanguage) { _, newLanguage in
                engine.language = newLanguage
            }
            .onDisappear { engine.cancel() }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") { dismiss() }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(AppTheme.quantumPurple)
                }
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 6) {
                        Image(systemName: "waveform.badge.mic")
                            .foregroundColor(AppTheme.quantumPurple)
                        Text("Ask by Voice")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                    }
                }
            }
        }
    }
    
    private var chronologicalInteractions: [VoiceHealthInteraction] {
        store.voiceInteractions.sorted { $0.timestamp < $1.timestamp }
    }
    
    private func scrollToLatest(_ proxy: ScrollViewProxy, animated: Bool) {
        guard let lastID = chronologicalInteractions.last?.id else { return }
        if animated {
            withAnimation(.easeOut(duration: 0.3)) { proxy.scrollTo(lastID, anchor: .bottom) }
        } else {
            proxy.scrollTo(lastID, anchor: .bottom)
        }
    }
    
    private func toggleVoiceListening() {
        HapticManager.shared.impact(style: isListening ? .medium : .heavy)
        engine.toggleListening()
    }
    
    private func submitVoiceQuery(_ query: String) {
        engine.ask(query)
    }
}

// MARK: - Voice Interaction Bubble View
struct VoiceInteractionBubbleView: View {
    let interaction: VoiceHealthInteraction
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // User Spoken Question (Cyan bubble)
            HStack {
                Spacer()
                HStack(spacing: 6) {
                    Text(interaction.userQuestion)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                    Image(systemName: "mic.fill")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.8))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(AppTheme.quantumPurple)
                )
            }
            
            // AI Clinical Spoken Response
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    HStack(spacing: 5) {
                        Image(systemName: "cross.circle.fill")
                            .foregroundColor(interaction.isEmergencyWarning ? AppTheme.primaryRed : AppTheme.cyberCyan)
                            .font(.system(size: 12))
                        Text("MediRoutine AI")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(.primary)
                    }
                    
                    Spacer()
                    
                    Text(interaction.category)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(interaction.isEmergencyWarning ? AppTheme.primaryRed : AppTheme.cyberCyan)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill((interaction.isEmergencyWarning ? AppTheme.primaryRed : AppTheme.cyberCyan).opacity(0.12)))
                }
                
                Text(interaction.spokenAnswer)
                    .font(.system(size: 13, design: .rounded))
                    .foregroundColor(.primary)
                    .lineSpacing(3)
                
                if let suggestion = interaction.actionSuggestion {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.turn.down.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(AppTheme.neonGreen)
                        Text("Action: \(suggestion)")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(AppTheme.neonGreen)
                    }
                    .padding(.top, 2)
                }
            }
            .padding(14)
            .liquidGlass(
                cornerRadius: 16,
                accentColor: (interaction.isEmergencyWarning ? AppTheme.primaryRed : AppTheme.quantumPurple).opacity(0.35),
                elevation: 2
            )
        }
    }
}
