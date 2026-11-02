import SwiftUI

enum AppTheme {
    // MARK: - Futuristic Biotech Brand Colors
    static let primaryRed = Color(red: 235/255, green: 45/255, blue: 75/255)         // #EB2D4B Cyber Crimson
    static let primaryGradientStart = Color(red: 255/255, green: 65/255, blue: 95/255)
    static let primaryGradientEnd = Color(red: 215/255, green: 30/255, blue: 60/255)
    
    // Cyber & Biotech Accents
    static let cyberCyan = Color(red: 0/255, green: 220/255, blue: 255/255)         // #00DCFF
    static let neonGreen = Color(red: 16/255, green: 220/255, blue: 130/255)        // #10DC82
    static let quantumPurple = Color(red: 168/255, green: 85/255, blue: 247/255)    // #A855F7
    static let electricAmber = Color(red: 251/255, green: 175/255, blue: 30/255)    // #FBAF1E
    
    // Backgrounds & Surface Cards
    static let cardBackgroundLight = Color.white
    static let cardBackgroundDark = Color(red: 18/255, green: 24/255, blue: 38/255)
    
    static let screenBackgroundLight = Color(red: 246/255, green: 248/255, blue: 252/255)
    static let screenBackgroundDark = Color(red: 10/255, green: 14/255, blue: 24/255)
    
    static let successGreen = Color(red: 16/255, green: 198/255, blue: 110/255)
    static let alertOrange = Color(red: 249/255, green: 115/255, blue: 22/255)
    static let infoBlue = Color(red: 14/255, green: 165/255, blue: 233/255)
    
    // MARK: - Futuristic Gradients
    static var heroRedGradient: LinearGradient {
        LinearGradient(
            colors: [primaryGradientStart, primaryGradientEnd],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
    
    static var cyberCyanGradient: LinearGradient {
        LinearGradient(
            colors: [Color(red: 0/255, green: 210/255, blue: 255/255), Color(red: 0/255, green: 140/255, blue: 255/255)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
    
    static var neonGreenGradient: LinearGradient {
        LinearGradient(
            colors: [Color(red: 20/255, green: 230/255, blue: 140/255), Color(red: 5/255, green: 180/255, blue: 100/255)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
    
    static var quantumPurpleGradient: LinearGradient {
        LinearGradient(
            colors: [Color(red: 180/255, green: 90/255, blue: 255/255), Color(red: 120/255, green: 40/255, blue: 230/255)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
    
    static var sosPulsingGradient: LinearGradient {
        LinearGradient(
            colors: [Color(red: 255/255, green: 50/255, blue: 75/255), Color(red: 195/255, green: 15/255, blue: 35/255)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Hex Color Support
extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var rgbValue: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&rgbValue)
        let r = Double((rgbValue & 0xFF0000) >> 16) / 255.0
        let g = Double((rgbValue & 0x00FF00) >> 8) / 255.0
        let b = Double(rgbValue & 0x0000FF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}

// MARK: - Liquid Glass Component Modifier
struct LiquidGlassModifier: ViewModifier {
    @Environment(\.colorScheme) var colorScheme
    var cornerRadius: CGFloat = 20
    var accentColor: Color = Color.clear
    var elevation: CGFloat = 6
    
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .shadow(
                    color: Color.black.opacity(colorScheme == .dark ? 0.35 : 0.06),
                    radius: elevation,
                    x: 0,
                    y: elevation / 2
                )
        } else {
            content
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            colorScheme == .dark
                                ? Color(red: 18/255, green: 24/255, blue: 40/255).opacity(0.82)
                                : Color.white.opacity(0.86)
                        )
                )
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(colorScheme == .dark ? 0.45 : 0.85),
                                    accentColor != Color.clear ? accentColor.opacity(0.4) : Color.white.opacity(0.15),
                                    Color.white.opacity(colorScheme == .dark ? 0.05 : 0.25)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.1
                        )
                )
                .shadow(
                    color: (accentColor != Color.clear ? accentColor : Color.black)
                        .opacity(colorScheme == .dark ? 0.28 : 0.07),
                    radius: elevation,
                    x: 0,
                    y: max(elevation / 2, 2)
                )
        }
    }
}

// MARK: - Liquid Glass Dock Background Modifier
struct LiquidGlassDockBackgroundModifier: ViewModifier {
    @Environment(\.colorScheme) var colorScheme
    var cornerRadius: CGFloat = 32
    
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(colorScheme == .dark ? 0.38 : 0.85),
                                    Color.white.opacity(colorScheme == .dark ? 0.08 : 0.22),
                                    Color.clear
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1.2
                        )
                )
                .shadow(
                    color: Color.black.opacity(colorScheme == .dark ? 0.42 : 0.12),
                    radius: 20,
                    x: 0,
                    y: 8
                )
        } else {
            content
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            colorScheme == .dark
                                ? Color(red: 20/255, green: 26/255, blue: 42/255).opacity(0.85)
                                : Color.white.opacity(0.90)
                        )
                )
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(colorScheme == .dark ? 0.4 : 0.85),
                                    Color.white.opacity(colorScheme == .dark ? 0.08 : 0.22),
                                    Color.clear
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1.2
                        )
                )
                .shadow(
                    color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.12),
                    radius: 20,
                    x: 0,
                    y: 8
                )
        }
    }
}

// MARK: - Hologram Shimmer View Modifier (Lightweight GPU-Optimized)
struct HologramShimmerModifier: ViewModifier {
    @State private var phase: CGFloat = -1.0
    var isActive: Bool = true
    
    func body(content: Content) -> some View {
        content
            .overlay(
                GeometryReader { geo in
                    if isActive {
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0),
                                Color.white.opacity(0.18),
                                AppTheme.cyberCyan.opacity(0.12),
                                Color.white.opacity(0)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .frame(width: geo.size.width * 0.7)
                        .offset(x: phase * geo.size.width * 1.5)
                        .blendMode(.screen)
                        .allowsHitTesting(false)
                    }
                }
                .clipped()
            )
            .onAppear {
                if isActive {
                    withAnimation(Animation.linear(duration: 3.5).repeatForever(autoreverses: false)) {
                        phase = 1.5
                    }
                }
            }
    }
}

// MARK: - ECG Heartbeat Waveform Shape & Component (Medical-Grade Continuous Cardiac Trace)
struct ECGHeartbeatView: View {
    var strokeColor: Color = AppTheme.primaryRed
    var lineWidth: CGFloat = 2.0
    var height: CGFloat = 36
    var bpm: Double = 72.0
    var showGrid: Bool = false
    var showGlowHead: Bool = true
    
    init(
        strokeColor: Color = AppTheme.primaryRed,
        tintColor: Color? = nil,
        lineWidth: CGFloat = 2.0,
        height: CGFloat = 36,
        bpm: Double = 72.0,
        showGrid: Bool = false,
        showGlowHead: Bool = true
    ) {
        self.strokeColor = tintColor ?? strokeColor
        self.lineWidth = lineWidth
        self.height = height
        self.bpm = bpm
        self.showGrid = showGrid
        self.showGlowHead = showGlowHead
    }
    
    // Smooth physiological P-Q-R-S-T wave function (C-infinity smooth)
    private static func cardiacDeflection(u: Double) -> Double {
        var p = u.truncatingRemainder(dividingBy: 1.0)
        if p < 0 { p += 1.0 }
        
        // P-Wave (Atrial Depolarization)
        let pWave = 0.16 * exp(-pow((p - 0.18) / 0.038, 2))
        
        // Q-Wave (Septal Depolarization - slight negative dip)
        let qWave = -0.12 * exp(-pow((p - 0.33) / 0.014, 2))
        
        // R-Peak (Ventricular Depolarization - towering positive spike)
        let rPeak = 0.96 * exp(-pow((p - 0.37) / 0.016, 2))
        
        // S-Wave (Late Ventricular Activation - sharp downward plunge)
        let sWave = -0.34 * exp(-pow((p - 0.41) / 0.017, 2))
        
        // T-Wave (Ventricular Repolarization - rounded positive dome)
        let tWave = 0.28 * exp(-pow((p - 0.64) / 0.062, 2))
        
        // Microscopic physiologic baseline drift for organic realism
        let baseline = 0.015 * sin(p * 2.0 * .pi)
        
        return pWave + qWave + rPeak + sWave + tWave + baseline
    }
    
    var body: some View {
        // 30 fps is visually identical for a slow ECG trace and halves the redraw work.
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            // Render off the main thread so scrolling and taps never wait on the trace.
            Canvas(rendersAsynchronously: true) { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate
                let beatsPerSecond = max(bpm, 40.0) / 60.0
                let midY = size.height / 2
                let amplitude = size.height * 0.46
                
                // 1. Optional Clinical Telemetry Grid Lines
                if showGrid {
                    var gridPath = Path()
                    let gridStepX: CGFloat = 12.0
                    for x in stride(from: 0, through: size.width, by: gridStepX) {
                        gridPath.move(to: CGPoint(x: x, y: 0))
                        gridPath.addLine(to: CGPoint(x: x, y: size.height))
                    }
                    let gridStepY: CGFloat = 8.0
                    for y in stride(from: 0, through: size.height, by: gridStepY) {
                        gridPath.move(to: CGPoint(x: 0, y: y))
                        gridPath.addLine(to: CGPoint(x: size.width, y: y))
                    }
                    context.stroke(
                        gridPath,
                        with: .color(strokeColor.opacity(0.12)),
                        lineWidth: 0.5
                    )
                }
                
                // Isoelectric 0mV Baseline Guide
                var baselinePath = Path()
                baselinePath.move(to: CGPoint(x: 0, y: midY))
                baselinePath.addLine(to: CGPoint(x: size.width, y: midY))
                context.stroke(
                    baselinePath,
                    with: .color(strokeColor.opacity(0.15)),
                    style: StrokeStyle(lineWidth: 0.75, dash: [4, 4])
                )
                
                // 2. High-Precision Continuous Cardiac Waveform
                let cyclesVisible = max(size.width / 140.0, 1.2)
                let phase = time * beatsPerSecond
                
                var tracePath = Path()
                let stepX: CGFloat = 3.0
                var firstPoint = true
                var leadHeadPoint: CGPoint = CGPoint(x: size.width, y: midY)
                
                for x in stride(from: 0, through: size.width, by: stepX) {
                    let normX = Double(x / size.width)
                    let u = (normX * cyclesVisible) - phase
                    let deflection = Self.cardiacDeflection(u: u)
                    let y = midY - CGFloat(deflection) * amplitude
                    let pt = CGPoint(x: x, y: y)
                    
                    if firstPoint {
                        tracePath.move(to: pt)
                        firstPoint = false
                    } else {
                        tracePath.addLine(to: pt)
                    }
                    leadHeadPoint = pt
                }
                
                // Layer A: Outer Neon Glow Path
                context.stroke(
                    tracePath,
                    with: .color(strokeColor.opacity(0.28)),
                    style: StrokeStyle(lineWidth: lineWidth + 2.8, lineCap: .round, lineJoin: .round)
                )
                
                // Layer B: Vivid Primary Cardiac Trace
                context.stroke(
                    tracePath,
                    with: .linearGradient(
                        Gradient(colors: [
                            strokeColor.opacity(0.35),
                            strokeColor.opacity(0.85),
                            strokeColor,
                            strokeColor.opacity(0.95)
                        ]),
                        startPoint: CGPoint(x: 0, y: midY),
                        endPoint: CGPoint(x: size.width, y: midY)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
                )
                
                // 3. Glowing Lead Phosphor Beacon / Radar Head
                if showGlowHead {
                    // Outer halo glow
                    let haloSize: CGFloat = 10.0
                    let haloRect = CGRect(
                        x: leadHeadPoint.x - haloSize / 2,
                        y: leadHeadPoint.y - haloSize / 2,
                        width: haloSize,
                        height: haloSize
                    )
                    context.fill(
                        Path(ellipseIn: haloRect),
                        with: .color(strokeColor.opacity(0.35))
                    )
                    
                    // Core intense blip
                    let dotSize: CGFloat = 4.0
                    let dotRect = CGRect(
                        x: leadHeadPoint.x - dotSize / 2,
                        y: leadHeadPoint.y - dotSize / 2,
                        width: dotSize,
                        height: dotSize
                    )
                    context.fill(
                        Path(ellipseIn: dotRect),
                        with: .color(.white)
                    )
                }
            }
        }
        .frame(height: height)
    }
}

// MARK: - View Extensions
extension View {
    func liquidGlass(cornerRadius: CGFloat = 20, accentColor: Color = Color.clear, elevation: CGFloat = 6) -> some View {
        self.modifier(LiquidGlassModifier(cornerRadius: cornerRadius, accentColor: accentColor, elevation: elevation))
    }
    
    func liquidGlassDockBackground(cornerRadius: CGFloat = 32) -> some View {
        self.modifier(LiquidGlassDockBackgroundModifier(cornerRadius: cornerRadius))
    }
    
    func modernCard(cornerRadius: CGFloat = 20, hasBorder: Bool = false, borderColor: Color = Color.clear) -> some View {
        self.modifier(LiquidGlassModifier(cornerRadius: cornerRadius, accentColor: borderColor, elevation: 5))
    }
    
    func futuristicCard(cornerRadius: CGFloat = 22, glowColor: Color = Color.clear, glowRadius: CGFloat = 0) -> some View {
        self.modifier(LiquidGlassModifier(cornerRadius: cornerRadius, accentColor: glowColor, elevation: 6))
    }
    
    func hologramShimmer(active: Bool = true) -> some View {
        self.modifier(HologramShimmerModifier(isActive: active))
    }
}
