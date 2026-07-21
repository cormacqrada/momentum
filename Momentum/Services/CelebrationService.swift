import Foundation
import AVFoundation
import UIKit
import AudioToolbox

// MARK: - Celebration Service

class CelebrationService {
    static let shared = CelebrationService()
    
    private var audioPlayer: AVAudioPlayer?
    
    // Celebration levels based on streak milestones
    enum CelebrationLevel {
        case everyday      // Normal completion
        case milestone7    // 7-day streak
        case milestone14   // 14-day streak
        case milestone30   // 30-day streak
        case milestone100  // 100-day streak
        case milestone365  // 365-day streak
        
        var confettiCount: Int {
            switch self {
            case .everyday: return 50
            case .milestone7: return 80
            case .milestone14: return 100
            case .milestone30: return 150
            case .milestone100: return 200
            case .milestone365: return 300
            }
        }
        
        var confettiColors: [UIColor] {
            switch self {
            case .everyday:
                return [
                    UIColor(hex: "FF6B6B") ?? .systemRed, // Coral (primary)
                    UIColor(hex: "4ECDC4") ?? .systemTeal, // Teal (secondary)
                    UIColor(hex: "FFE66D") ?? .systemYellow, // Yellow (accent)
                    UIColor(hex: "95E1A3") ?? .systemGreen  // Green (success)
                ]
            case .milestone7, .milestone14:
                return [
                    UIColor(hex: "FF6B6B") ?? .systemRed,
                    UIColor(hex: "FF8E53") ?? .systemOrange, // Orange
                    UIColor(hex: "FFE66D") ?? .systemYellow,
                    UIColor(hex: "FFD93D") ?? .systemYellow  // Gold
                ]
            case .milestone30, .milestone100, .milestone365:
                return [
                    UIColor(hex: "FF4500") ?? .systemRed, // Red-orange
                    UIColor(hex: "FF6B00") ?? .systemOrange, // Orange
                    UIColor(hex: "FFD700") ?? .systemYellow, // Gold
                    UIColor(hex: "FFA500") ?? .systemOrange, // Orange
                    UIColor(hex: "FFEC8B") ?? .systemYellow  // Light gold
                ]
            }
        }
        
        var backgroundColor: UIColor {
            switch self {
            case .everyday, .milestone7, .milestone14:
                return UIColor(hex: "FF9500") ?? .systemOrange // Amber
            case .milestone30, .milestone100, .milestone365:
                return UIColor(hex: "FF6B00") ?? .systemOrange // Deep orange
            }
        }
        
        var headerText: String {
            switch self {
            case .everyday: return "Lesson Complete!"
            case .milestone7: return "One Week Strong!"
            case .milestone14: return "Two Week Warrior!"
            case .milestone30: return "Monthly Master!"
            case .milestone100: return "Century Champion!"
            case .milestone365: return "Year Long Legend!"
            }
        }
        
        var streakText: String {
            switch self {
            case .everyday: return "Streak Extended!"
            case .milestone7: return "You're on fire!"
            case .milestone14: return "Keep the momentum!"
            case .milestone30: return "Incredible dedication!"
            case .milestone100: return "Unbelievable streak!"
            case .milestone365: return "Legendary commitment!"
            }
        }
    }
    
    // MARK: - Sound Generation
    
    func playChime(level: CelebrationLevel) {
        // Use Taptic Engine vibrations with patterns that feel like sounds
        // These work even in silent mode and provide clear feedback
        
        // Also trigger enhanced haptics
        triggerHaptics(level: level)
        
        // Play system sounds if available (may not be audible in silent mode)
        // These provide additional feedback when device is not muted
        DispatchQueue.global(qos: .userInitiated).async {
            switch level {
            case .everyday:
                // Single satisfying tap
                AudioServicesPlaySystemSound(1519) // Peek sound
            case .milestone7:
                // Double chime pattern
                AudioServicesPlaySystemSound(1519)
                Thread.sleep(forTimeInterval: 0.1)
                AudioServicesPlaySystemSound(1520) // Pop sound
            case .milestone14:
                // Triple chime
                AudioServicesPlaySystemSound(1519)
                Thread.sleep(forTimeInterval: 0.08)
                AudioServicesPlaySystemSound(1520)
                Thread.sleep(forTimeInterval: 0.08)
                AudioServicesPlaySystemSound(1521)
            case .milestone30, .milestone100:
                // Celebration pattern
                AudioServicesPlaySystemSound(1520)
                Thread.sleep(forTimeInterval: 0.06)
                AudioServicesPlaySystemSound(1520)
                Thread.sleep(forTimeInterval: 0.06)
                AudioServicesPlaySystemSound(1521)
                Thread.sleep(forTimeInterval: 0.06)
                AudioServicesPlaySystemSound(1521)
            case .milestone365:
                // Big celebration
                for _ in 0..<5 {
                    AudioServicesPlaySystemSound(1520)
                    Thread.sleep(forTimeInterval: 0.05)
                }
            }
        }
        
        // Visual feedback in console
        print("🔊 Playing \(level) chime")
    }
    
    // MARK: - Haptic Feedback
    
    func triggerHaptics(level: CelebrationLevel) {
        switch level {
        case .everyday:
            // Satisfying double-tap with success
            let medium = UIImpactFeedbackGenerator(style: .medium)
            let heavy = UIImpactFeedbackGenerator(style: .heavy)
            let success = UINotificationFeedbackGenerator()
            
            medium.prepare()
            heavy.prepare()
            success.prepare()
            
            medium.impactOccurred()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                heavy.impactOccurred()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                success.notificationOccurred(.success)
            }
            
        case .milestone7:
            // Building celebration - 4 pulses + success
            let heavy = UIImpactFeedbackGenerator(style: .heavy)
            let success = UINotificationFeedbackGenerator()
            heavy.prepare()
            success.prepare()
            
            for i in 0..<4 {
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.08) {
                    heavy.impactOccurred()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.36) {
                success.notificationOccurred(.success)
            }
            
        case .milestone14:
            // Strong celebration - 5 pulses rising + double success
            let heavy = UIImpactFeedbackGenerator(style: .heavy)
            let success = UINotificationFeedbackGenerator()
            heavy.prepare()
            success.prepare()
            
            for i in 0..<5 {
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.07) {
                    heavy.impactOccurred()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                success.notificationOccurred(.success)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                success.notificationOccurred(.success)
            }
            
        case .milestone30:
            // Major celebration - rapid fire + triple success
            let heavy = UIImpactFeedbackGenerator(style: .heavy)
            let success = UINotificationFeedbackGenerator()
            heavy.prepare()
            success.prepare()
            
            for i in 0..<6 {
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.06) {
                    heavy.impactOccurred()
                }
            }
            for i in 0..<3 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4 + Double(i) * 0.1) {
                    success.notificationOccurred(.success)
                }
            }
            
        case .milestone100, .milestone365:
            // Epic celebration - sustained rumble + celebration burst
            let heavy = UIImpactFeedbackGenerator(style: .heavy)
            let success = UINotificationFeedbackGenerator()
            heavy.prepare()
            success.prepare()
            
            // Long rumble
            for i in 0..<8 {
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.05) {
                    heavy.impactOccurred()
                }
            }
            // Celebration burst
            for i in 0..<4 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45 + Double(i) * 0.08) {
                    success.notificationOccurred(.success)
                }
            }
        }
    }
    
    // Light haptic for number counting animation
    func triggerLightHaptic() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred()
    }
    
    // MARK: - Level Detection
    
    func celebrationLevel(for streak: Int) -> CelebrationLevel {
        if streak >= 365 { return .milestone365 }
        if streak >= 100 { return .milestone100 }
        if streak >= 30 { return .milestone30 }
        if streak >= 14 { return .milestone14 }
        if streak >= 7 { return .milestone7 }
        return .everyday
    }
    
    // Check if streak is a milestone day (the day you hit it)
    func isMilestoneDay(_ streak: Int) -> Bool {
        let milestones = [7, 14, 30, 100, 365]
        return milestones.contains(streak)
    }
}

