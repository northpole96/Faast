//
//  ContentView.swift
//  Faast
//
//  Created by Rajesh Khuntia on 23/02/26.
//

import SwiftUI
import Combine

// MARK: - Models
struct FastingStage: Identifiable {
    let id = UUID()
    let name: String
    let range: ClosedRange<Double> // Hours
    let icon: String
    let color: Color
    let description: String
}

// MARK: - Constants
struct FastingConstants {
    static let totalHours: Double = 18.0
    static let stages: [FastingStage] = [
        FastingStage(name: "Blood Sugar Rises", range: 0...4, icon: "drop.fill", color: .blue, description: "Your body is processing your last meal."),
        FastingStage(name: "Blood Sugar Drops", range: 4...12, icon: "arrow.down.circle.fill", color: .cyan, description: "Insulin levels start to decline."),
        FastingStage(name: "Fat Burning", range: 12...14, icon: "flame.fill", color: .orange, description: "Your body switches to burning fat for energy."),
        FastingStage(name: "Ketosis", range: 14...16, icon: "bolt.fill", color: .yellow, description: "Ketone bodies become a main energy source."),
        FastingStage(name: "Autophagy", range: 16...18, icon: "leaf.fill", color: .green, description: "Body begins cellular cleanup and repair.")
    ]
}

// MARK: - Views
struct ContentView: View {
    @State private var progressPercent: Double = 0.0 // 0 to 1
    @State private var isPlaying: Bool = false
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    
    var currentHours: Double {
        progressPercent * FastingConstants.totalHours
    }
    
    var currentStageIndex: Int {
        let index = FastingConstants.stages.firstIndex { $0.range.contains(currentHours) } ?? 
                    (currentHours >= FastingConstants.totalHours ? FastingConstants.stages.count - 1 : 0)
        return index
    }
    
    // MARK: - Layout Constants
    private let totalSweep: Double = 180.0
    private let startAngle: Double = 180.0 // 9 o'clock
    private let gap: Double = 12.0
    private let minimizedSweep: Double = 15.0
    private let transitionDurationHours: Double = 0.5 // Transition takes half an hour to complete
    
    private var expandedSweep: Double {
        totalSweep - (Double(FastingConstants.stages.count - 1) * (minimizedSweep + gap))
    }
    
    // The radius for the main gauge (Arc paths)
    private let gaugeRadius: CGFloat = 160.0
    
    var body: some View {
        ZStack {
            // Dark Workspace Background
            Color(red: 0.03, green: 0.03, blue: 0.05)
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                Spacer()
                
                // MARK: - Dynamic Half-Circle Gauge
                ZStack {
                    ForEach(0..<FastingConstants.stages.count, id: \.self) { index in
                        let stage = FastingConstants.stages[index]
                        
                        // Calculate dynamically continuous angles based on current time
                        let (sAngle, eAngle) = calculateDynamicAngles(for: index, currentHours: currentHours)
                        
                        // 1. Background Track
                        ArcShape(startAngle: .degrees(sAngle), endAngle: .degrees(eAngle))
                            .stroke(Color.white.opacity(0.04), style: StrokeStyle(lineWidth: 24, lineCap: .round))
                            .frame(width: gaugeRadius * 2, height: gaugeRadius * 2)
                        
                        // 2. Dynamic Progress Fill
                        let segmentProgress: Double = {
                            if currentHours >= stage.range.upperBound { return 1.0 }
                            if currentHours <= stage.range.lowerBound { return 0.0 }
                            let duration = stage.range.upperBound - stage.range.lowerBound
                            let elapsed = currentHours - stage.range.lowerBound
                            return elapsed / duration
                        }()
                        
                        if segmentProgress > 0 {
                            let progressEnd = sAngle + (eAngle - sAngle) * segmentProgress
                            ArcShape(startAngle: .degrees(sAngle), endAngle: .degrees(progressEnd))
                                .stroke(
                                    LinearGradient(
                                        colors: [stage.color.opacity(0.8), stage.color],
                                        startPoint: .init(x: 0, y: 0.5),
                                        endPoint: .init(x: 1, y: 0.5)
                                    ),
                                    style: StrokeStyle(lineWidth: 26, lineCap: .round)
                                )
                                .frame(width: gaugeRadius * 2, height: gaugeRadius * 2)
                                .shadow(color: stage.color.opacity(segmentProgress > 0 && segmentProgress < 1 ? 0.4 : 0.0), radius: segmentProgress > 0 && segmentProgress < 1 ? 12 : 0)
                        }
                        
                        // 3. Stage Marker
                        let isLastStage = index == FastingConstants.stages.count - 1
                        let isActuallyCurrent = (segmentProgress > 0 && segmentProgress < 1) || (isLastStage && segmentProgress >= 1.0)

                        let markerAngle: Double = {
                            if isLastStage && segmentProgress >= 1.0 {
                                return eAngle // Pin finish line for the end of the fast
                            }
                            if index == 0 && progressPercent == 0 {
                                return sAngle // Exception: 1st segment starts at the very beginning
                            }
                            if segmentProgress > 0 && segmentProgress < 1.0 {
                                return sAngle + (eAngle - sAngle) * segmentProgress // Path follow
                            }
                            return sAngle + (eAngle - sAngle) * 0.5 // Default center for inactive slots
                        }()
                            
                        StageMarker(
                            icon: stage.icon,
                            angle: .degrees(markerAngle),
                            isCurrent: isActuallyCurrent,
                            color: stage.color,
                            radius: gaugeRadius,
                            percentage: isActuallyCurrent ? "\(Int(progressPercent * 100))%" : nil
                        )
                    }
                    
                    // Center Display
                    VStack(spacing: 6) {
                        Text(FastingConstants.stages[currentStageIndex].name.uppercased())
                            .font(.system(size: 13, weight: .black, design: .rounded))
                            .foregroundColor(FastingConstants.stages[currentStageIndex].color)
                            .tracking(3)
                            .padding(.bottom, 4)
                        
                        Text(formatDuration(hours: currentHours))
                            .font(.system(size: 52, weight: .black, design: .monospaced))
                            .foregroundColor(.white)
                            .contentTransition(.numericText())
                        
                        HStack(spacing: 8) {
                            Circle().fill(FastingConstants.stages[currentStageIndex].color).frame(width: 8, height: 8)
                            Text("ACTIVE FAST")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.white.opacity(0.4))
                        }
                    }
                    .offset(y: -20)
                }
                // 🔥 ANIMATION CONTROL: Slower, smoother spring transition
                // Removed animation on currentStageIndex as segments now transition continuously
                .animation(.linear(duration: 0.1), value: progressPercent)
                .padding(.top, 60)
                
                Spacer()
                
                // MARK: - Stage Insight Card
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 15) {
                        Image(systemName: FastingConstants.stages[currentStageIndex].icon)
                            .font(.title2)
                            .foregroundColor(FastingConstants.stages[currentStageIndex].color)
                            .frame(width: 50, height: 50)
                            .background(FastingConstants.stages[currentStageIndex].color.opacity(0.1))
                            .clipShape(Circle())
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("METABOLIC STATE")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white.opacity(0.4))
                            Text(FastingConstants.stages[currentStageIndex].name)
                                .font(.system(size: 20, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                        }
                    }
                    
                    Text(FastingConstants.stages[currentStageIndex].description)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.white.opacity(0.5))
                        .lineSpacing(4)
                }
                .padding(25)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 32)
                        .fill(Color.white.opacity(0.04))
                        .overlay(
                            RoundedRectangle(cornerRadius: 32)
                                .stroke(Color.white.opacity(0.08), lineWidth: 1)
                        )
                )
                .padding(.horizontal, 25)
                
                Spacer()
                
                // MARK: - Debug & Controls
                VStack(spacing: 20) {
                    // Play/Pause Button
                    Button(action: {
                        withAnimation(.spring()) {
                            isPlaying.toggle()
                        }
                    }) {
                        HStack(spacing: 12) {
                            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                                .font(.title3.bold())
                            Text(isPlaying ? "FASTING ACTIVE" : "START FASTING")
                                .font(.system(size: 14, weight: .black, design: .rounded))
                                .tracking(1)
                        }
                        .foregroundColor(isPlaying ? .white : .black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(
                            ZStack {
                                if isPlaying {
                                    RoundedRectangle(cornerRadius: 18)
                                        .stroke(FastingConstants.stages[currentStageIndex].color.opacity(0.5), lineWidth: 2)
                                    RoundedRectangle(cornerRadius: 18)
                                        .fill(FastingConstants.stages[currentStageIndex].color.opacity(0.1))
                                } else {
                                    RoundedRectangle(cornerRadius: 18)
                                        .fill(FastingConstants.stages[currentStageIndex].color)
                                }
                            }
                        )
                    }
                    .padding(.horizontal, 25)
                    
                    // Slider Control
                    VStack(spacing: 15) {
                        HStack {
                            Label("MANUAL SCRUBBER", systemImage: "hand.tap.fill")
                                .font(.system(size: 10, weight: .heavy))
                                .foregroundColor(.white.opacity(0.3))
                            Spacer()
                            Text("\(Int(progressPercent * 100))%")
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundColor(FastingConstants.stages[currentStageIndex].color)
                        }
                        
                        Slider(value: $progressPercent, in: 0...1)
                            .accentColor(FastingConstants.stages[currentStageIndex].color)
                            .onChange(of: progressPercent) { _ in
                                // Pause if manually scrubbing (optional UX choice)
                                // isPlaying = false 
                            }
                    }
                    .padding(20)
                    .background(Color.black.opacity(0.3))
                    .cornerRadius(28)
                    .padding(.horizontal, 25)
                }
                .padding(.bottom, 30)
            }
        }
        .onReceive(timer) { _ in
            if isPlaying {
                let secondIncrement = 1.0 / (FastingConstants.totalHours * 3600.0)
                if progressPercent < 1.0 {
                    progressPercent += secondIncrement
                } else {
                    isPlaying = false
                }
            }
        }
    }
    
    // MARK: - Continuous Transition Logic
    private func getSweepFactors(currentHours: Double) -> [Double] {
        var factors = Array(repeating: 0.0, count: FastingConstants.stages.count)
        
        // Find which stage we are currently in
        let currentIndex = FastingConstants.stages.firstIndex { $0.range.contains(currentHours) } ?? 
                          (currentHours >= FastingConstants.totalHours ? FastingConstants.stages.count - 1 : 0)
        
        let stage = FastingConstants.stages[currentIndex]
        let timeRemainingInStage = stage.range.upperBound - currentHours
        
        factors[currentIndex] = 1.0 // By default, current is fully expanded
        
        // If we are near the very end of the current stage, begin the continuous handoff
        if timeRemainingInStage <= transitionDurationHours && currentIndex < FastingConstants.stages.count - 1 {
            // How far along in the transition are we? (0.0 to 1.0)
            // 0.0 means transition just started (0.5 hrs remaining)
            // 1.0 means transition is complete (0 hrs remaining, right on the boundary)
            let transitionProgress = 1.0 - (timeRemainingInStage / transitionDurationHours)
            
            // Current stage contracts proportionally
            factors[currentIndex] = 1.0 - transitionProgress
            // Next stage expands proportionally
            factors[currentIndex + 1] = transitionProgress
        }
        
        return factors
    }
    
    private func calculateDynamicAngles(for targetIndex: Int, currentHours: Double) -> (Double, Double) {
        let factors = getSweepFactors(currentHours: currentHours)
        
        var currentStart = startAngle
        var targetSweep = minimizedSweep
        
        for i in 0..<FastingConstants.stages.count {
            // Factor is 0 (fully minimized) to 1 (fully expanded)
            let dynamicSweepForI = minimizedSweep + (expandedSweep - minimizedSweep) * factors[i]
            
            if i == targetIndex {
                targetSweep = dynamicSweepForI
                break
            }
            
            currentStart += dynamicSweepForI + gap
        }
        
        return (currentStart, currentStart + targetSweep)
    }
    
    private func formatDuration(hours: Double) -> String {
        let totalSeconds = Int(hours * 3600)
        let h = totalSeconds / 3600
        let m = (totalSeconds % 3600) / 60
        let s = totalSeconds % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }
}

// MARK: - Supporting Shapes & Views
struct ArcShape: Shape {
    var startAngle: Angle
    var endAngle: Angle
    
    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(startAngle.degrees, endAngle.degrees) }
        set {
            startAngle = .degrees(newValue.first)
            endAngle = .degrees(newValue.second)
        }
    }
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addArc(
            center: CGPoint(x: rect.midX, y: rect.midY),
            radius: rect.width / 2,
            startAngle: startAngle,
            endAngle: endAngle,
            clockwise: false
        )
        return path
    }
}

// MARK: - Updated Stage Marker
struct StageMarker: View {
    let icon: String
    let angle: Angle
    let isCurrent: Bool
    let color: Color
    let radius: CGFloat
    let percentage: String?
    
    var body: some View {
        ZStack {
            // Percentage Text: Placed on a larger radius AND rotated to be radial
            if let pct = percentage {
                Text(pct)
                    .font(.system(size: 8, weight: .medium, design: .monospaced))
                    .foregroundColor(Color.gray)
                    .rotationEffect(angle + .degrees(90))
                    .offset(
                        x: 35 * cos(CGFloat(angle.radians)),
                        y: 35 * sin(CGFloat(angle.radians))
                    )
                    .transition(.opacity)
            }
            
            // Icon Background
            Circle()
                .fill(isCurrent ? color : Color.white.opacity(0.00))
                .frame(width: isCurrent ? 44 : 26, height: isCurrent ? 44 : 26)
                .overlay(
                    Circle()
                        .stroke(isCurrent ? Color.white.opacity(0.3) : Color.clear, lineWidth: 1)
                )
                .shadow(color: isCurrent ? color.opacity(0.6) : .clear, radius: 10)
            
            Image(systemName: icon)
                .font(.system(size: isCurrent ? 18 : 10, weight: .bold))
                .foregroundColor(isCurrent ? .black : .white.opacity(0.8))
        }
        .offset(x: radius * cos(CGFloat(angle.radians)), y: radius * sin(CGFloat(angle.radians)))
    }
}

#Preview {
    ContentView()
}
