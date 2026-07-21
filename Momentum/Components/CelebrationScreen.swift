import SwiftUI

// MARK: - Celebration Screen (Full-Screen Takeover)

struct CelebrationScreen: View {
    @Environment(\.dismiss) private var dismiss
    let habit: Habit
    let streak: Int
    let level: CelebrationService.CelebrationLevel
    let onContinue: () -> Void
    
    private var completions: [Completion] {
        habit.completions ?? []
    }
    
    @State private var showConfetti = false
    @State private var showContent = false
    @State private var displayedStreak: Int = 0
    @State private var flameScale: CGFloat = 0.6
    @State private var flameOpacity: Double = 0
    @State private var showWeekView = false
    @State private var completedToday: Bool = false
    @State private var dismissTimer: Timer?
    
    private var isMilestone: Bool {
        CelebrationService.shared.isMilestoneDay(streak)
    }
    
    var body: some View {
        ZStack {
            // Flaming gradient background
            LinearGradient(
                colors: [
                    Color(red: 1.0, green: 0.3, blue: 0.0),      // Bright orange-red
                    Color(red: 1.0, green: 0.4, blue: 0.1),      // Orange
                    Color(red: 1.0, green: 0.5, blue: 0.0),      // Deep orange
                    Color(red: 0.9, green: 0.35, blue: 0.0),     // Darker orange
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            
            // Confetti layer
            if showConfetti {
                ConfettiView(
                    count: level.confettiCount,
                    colors: level.confettiColors
                )
                .ignoresSafeArea()
            }
            
            // Spark particles for milestones
            if isMilestone && showContent {
                SparkParticleView()
                    .ignoresSafeArea()
            }
            
            // Content
            if showContent {
                VStack(spacing: 0) {
                    Spacer()
                    
                    // Flame Animation with streak (centered)
                    ZStack {
                        // Large glow effect
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [
                                        .yellow.opacity(0.5),
                                        .orange.opacity(0.3),
                                        .red.opacity(0.1),
                                        .clear
                                    ],
                                    center: .center,
                                    startRadius: 60,
                                    endRadius: 150
                                )
                            )
                            .frame(width: 300, height: 300)
                        
                        // Large flame icon
                        Image(systemName: "flame.fill")
                            .font(.system(size: 120, weight: .regular))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: isMilestone ?
                                        [.red, .orange, .yellow, .white] :
                                        [.orange, .yellow],
                                    startPoint: .bottom,
                                    endPoint: .top
                                )
                            )
                            .scaleEffect(flameScale)
                            .opacity(flameOpacity)
                            .shadow(color: .orange.opacity(0.6), radius: 30, x: 0, y: 0)
                        
                        // Streak number inside flame
                        VStack(spacing: 6) {
                            Text("\(displayedStreak)")
                                .font(.system(size: 72, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                                .shadow(color: .black.opacity(0.4), radius: 4, x: 0, y: 2)
                            
                            Text("day streak")
                                .font(.system(size: 20, weight: .semibold, design: .rounded))
                                .foregroundColor(.white.opacity(0.95))
                        }
                        .scaleEffect(flameScale)
                        .opacity(flameOpacity)
                    }
                    .frame(height: 280)
                    
                    Spacer()
                    
                    // Streak heading and XP (centered)
                    VStack(spacing: Theme.Spacing.md) {
                        Text(level.streakText)
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                        
                        // XP earned
                        HStack(spacing: Theme.Spacing.sm) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 20))
                                .foregroundColor(.yellow)
                            Text("+10 XP")
                                .font(.system(size: 22, weight: .semibold, design: .rounded))
                                .foregroundColor(.white)
                        }
                    }
                    
                    Spacer()
                    
                    // Week calendar view (centered)
                    if showWeekView {
                        WeekStreakView(completions: completions, completedToday: completedToday)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                    
                    Spacer()
                    
                    // Hearts remaining at bottom
                    HStack(spacing: Theme.Spacing.sm) {
                        Image(systemName: "heart.fill")
                            .foregroundColor(.red)
                        Text("5 hearts")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.8))
                    }
                    .padding(.bottom, Theme.Spacing.xxl)
                }
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
        }
        .onAppear {
            // Trigger haptics and sound immediately
            CelebrationService.shared.playChime(level: level)
            
            // Show confetti immediately
            withAnimation {
                showConfetti = true
            }
            
            // Show content after brief delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                    showContent = true
                }
            }
            
            // Animate flame entrance
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.6, blendDuration: 0)) {
                    flameScale = 1.05
                    flameOpacity = 1.0
                }
                
                // Settle to normal scale
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        flameScale = 1.0
                    }
                }
                
                // Animate streak number counting up
                animateStreakCount()
            }
            
            // Show week view after delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                    showWeekView = true
                }
            }
            
            // Mark today as completed
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                completedToday = true
                CelebrationService.shared.triggerLightHaptic()
            }
            
            // Auto-dismiss after 3 seconds
            dismissTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: false) { _ in
                dismiss()
                onContinue()
            }
        }
        .onDisappear {
            dismissTimer?.invalidate()
        }
    }
    
    private func animateStreakCount() {
        let targetStreak = max(1, streak)
        let duration = 0.6
        let steps = min(targetStreak, 20)
        let stepDelay = duration / Double(steps)
        
        var currentStep = 0
        Timer.scheduledTimer(withTimeInterval: stepDelay, repeats: true) { timer in
            currentStep += 1
            let progress = Double(currentStep) / Double(steps)
            displayedStreak = Int(Double(targetStreak) * progress)
            
            // Light haptic for each tick
            CelebrationService.shared.triggerLightHaptic()
            
            if currentStep >= steps {
                displayedStreak = targetStreak
                timer.invalidate()
            }
        }
    }
}

// MARK: - Week Streak View

struct WeekStreakView: View {
    let completions: [Completion]
    let completedToday: Bool
    
    @State private var todayFillProgress: CGFloat = 0
    
    private let days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    private let calendar = Calendar.current
    private let todayIndex = Calendar.current.component(.weekday, from: Date()) - 1
    
    private func isCompletedOn(dayIndex: Int) -> Bool {
        // Get the date for this day of the current week
        guard let startOfWeek = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date())) else {
            return false
        }
        guard let targetDate = calendar.date(byAdding: .day, value: dayIndex, to: startOfWeek) else {
            return false
        }
        
        // Check if any completion matches this date
        return completions.contains { calendar.isDate($0.timestamp, inSameDayAs: targetDate) }
    }
    
    var body: some View {
        VStack(spacing: Theme.Spacing.md) {
            Text("This Week")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.8))
            
            HStack(spacing: Theme.Spacing.md) {
                ForEach(0..<7, id: \.self) { index in
                    VStack(spacing: Theme.Spacing.xs) {
                        Text(days[index])
                            .font(.system(size: 9, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.6))
                        
                        ZStack {
                            // Background circle
                            Circle()
                                .stroke(Color.white.opacity(0.2), lineWidth: 2)
                                .frame(width: 32, height: 32)
                            
                            // Filled circle - use actual completion data
                            if index < todayIndex {
                                // Past days - show based on actual completions
                                if isCompletedOn(dayIndex: index) {
                                    Circle()
                                        .fill(Color.orange)
                                        .frame(width: 28, height: 28)
                                        .overlay(
                                            Image(systemName: "flame.fill")
                                                .font(.system(size: 12))
                                                .foregroundColor(.white)
                                        )
                                } else {
                                    // Missed day - show empty ring
                                    Circle()
                                        .stroke(Color.white.opacity(0.3), lineWidth: 2)
                                        .frame(width: 28, height: 28)
                                }
                            } else if index == todayIndex {
                                // Today - animate the fill
                                Circle()
                                    .trim(from: 0, to: completedToday ? todayFillProgress : 0)
                                    .stroke(Color.orange, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                    .frame(width: 32, height: 32)
                                    .rotationEffect(.degrees(-90))
                                    .onAppear {
                                        if completedToday {
                                            withAnimation(.easeInOut(duration: 0.5)) {
                                                todayFillProgress = 1.0
                                            }
                                        }
                                    }
                                
                                if completedToday && todayFillProgress >= 0.99 {
                                    Circle()
                                        .fill(Color.orange)
                                        .frame(width: 28, height: 28)
                                        .overlay(
                                            Image(systemName: "flame.fill")
                                                .font(.system(size: 12))
                                                .foregroundColor(.white)
                                        )
                                        .transition(.scale(scale: 0.5).combined(with: .opacity))
                                }
                            } else {
                                // Future days - empty ring
                                Circle()
                                    .stroke(Color.white.opacity(0.15), lineWidth: 1)
                                    .frame(width: 28, height: 28)
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, Theme.Spacing.xl)
    }
}

// MARK: - Confetti View

struct ConfettiView: View {
    let count: Int
    let colors: [UIColor]
    
    @State private var particles: [ConfettiParticle] = []
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(particles) { particle in
                    ConfettiShape(color: Color(uiColor: particle.color), size: particle.size)
                        .offset(x: particle.x, y: particle.y)
                        .rotationEffect(.degrees(particle.rotation))
                        .opacity(particle.opacity)
                }
            }
            .onAppear {
                createParticles(in: geometry.size)
                animateParticles(in: geometry.size)
            }
        }
    }
    
    private func createParticles(in size: CGSize) {
        particles = []
        
        // Create particles from bottom edges
        for _ in 0..<count {
            // Randomly choose left, right, or bottom edge
            let edge = Int.random(in: 0..<3)
            let startX: CGFloat
            let startY: CGFloat
            
            switch edge {
            case 0: // Left edge
                startX = 0
                startY = CGFloat.random(in: size.height * 0.5...size.height)
            case 1: // Right edge
                startX = size.width
                startY = CGFloat.random(in: size.height * 0.5...size.height)
            default: // Bottom edge
                startX = CGFloat.random(in: 0...size.width)
                startY = size.height
            }
            
            let particle = ConfettiParticle(
                color: colors.randomElement()!,
                size: CGFloat.random(in: 8...16),
                x: startX,
                y: startY,
                rotation: Double.random(in: 0...360),
                opacity: 1.0
            )
            particles.append(particle)
        }
    }
    
    private func animateParticles(in size: CGSize) {
        for i in particles.indices {
            let delay = Double.random(in: 0...0.3)
            let duration = Double.random(in: 2.0...4.0)
            
            // Calculate target position (upward and outward)
            let targetX: CGFloat
            let targetY: CGFloat = -100 - CGFloat.random(in: 0...200)
            
            if particles[i].x < size.width / 2 {
                targetX = particles[i].x + CGFloat.random(in: -100...200)
            } else {
                targetX = particles[i].x + CGFloat.random(in: -200...100)
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                withAnimation(.easeOut(duration: duration)) {
                    particles[i].y = targetY
                    particles[i].x = targetX
                    particles[i].rotation = Double.random(in: 0...720)
                }
                
                // Fade out
                DispatchQueue.main.asyncAfter(deadline: .now() + duration - 0.5) {
                    withAnimation(.easeOut(duration: 0.5)) {
                        particles[i].opacity = 0
                    }
                }
            }
        }
    }
}

struct ConfettiParticle: Identifiable {
    let id = UUID()
    let color: UIColor
    let size: CGFloat
    var x: CGFloat
    var y: CGFloat
    var rotation: Double
    var opacity: Double
}

struct ConfettiShape: View {
    let color: Color
    let size: CGFloat
    
    var body: some View {
        // Random shape: square, circle, or triangle
        switch Int.random(in: 0..<3) {
        case 0:
            RoundedRectangle(cornerRadius: 2)
                .fill(color)
                .frame(width: size, height: size * 0.6)
        case 1:
            Circle()
                .fill(color)
                .frame(width: size * 0.5, height: size * 0.5)
        default:
            Triangle()
                .fill(color)
                .frame(width: size, height: size)
        }
    }
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Spark Particle View (for milestones)

struct SparkParticleView: View {
    @State private var sparks: [Spark] = []
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(sparks) { spark in
                    Circle()
                        .fill(spark.color)
                        .frame(width: spark.size, height: spark.size)
                        .offset(x: spark.x, y: spark.y)
                        .opacity(spark.opacity)
                }
            }
            .onAppear {
                createSparks(in: geometry.size)
            }
        }
    }
    
    private func createSparks(in size: CGSize) {
        let colors: [Color] = [.orange, .yellow, .red, .white]
        
        for _ in 0..<50 {
            let spark = Spark(
                color: colors.randomElement()!,
                size: CGFloat.random(in: 2...6),
                x: CGFloat.random(in: 0...size.width),
                y: size.height + CGFloat.random(in: 0...100),
                opacity: 1.0
            )
            sparks.append(spark)
        }
        
        // Animate sparks rising
        for i in sparks.indices {
            let delay = Double.random(in: 0...2.0)
            let duration = Double.random(in: 3.0...6.0)
            
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                withAnimation(.easeOut(duration: duration)) {
                    sparks[i].y = CGFloat.random(in: -100...0)
                    sparks[i].x += CGFloat.random(in: -50...50)
                    sparks[i].opacity = 0
                }
            }
        }
        
        // Continuously create new sparks
        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            let newSpark = Spark(
                color: colors.randomElement()!,
                size: CGFloat.random(in: 2...6),
                x: CGFloat.random(in: 0...size.width),
                y: size.height,
                opacity: 1.0
            )
            sparks.append(newSpark)
            
            let index = sparks.count - 1
            withAnimation(.easeOut(duration: Double.random(in: 3...6))) {
                sparks[index].y = CGFloat.random(in: -100...0)
                sparks[index].opacity = 0
            }
        }
    }
}

struct Spark: Identifiable {
    let id = UUID()
    let color: Color
    let size: CGFloat
    var x: CGFloat
    var y: CGFloat
    var opacity: Double
}

#Preview {
    let habit = Habit(name: "Test", emoji: "📚")
    CelebrationScreen(
        habit: habit,
        streak: 7,
        level: .milestone7,
        onContinue: {}
    )
}
