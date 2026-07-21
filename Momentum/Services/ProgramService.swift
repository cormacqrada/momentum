import Foundation
import SwiftData

// MARK: - Program Service

class ProgramService {
    static let shared = ProgramService()
    
    private init() {}
    
    // MARK: - Accumulation Tracking
    
    /// Calculate total accumulated quantity from linked habits' completions
    func totalAccumulatedQuantity(program: Program, habits: [Habit]) -> Int {
        let linkedHabits = habits.filter { program.linkedHabitIds.contains($0.id) }
        
        var total = 0
        for habit in linkedHabits {
            let completions = habit.completions ?? []
            total += completions.reduce(0) { $0 + $1.quantity }
        }
        
        return total
    }
    
    /// Calculate accumulated quantity for a specific habit
    func accumulatedQuantity(habit: Habit) -> Int {
        let completions = habit.completions ?? []
        return completions.reduce(0) { $0 + $1.quantity }
    }
    
    // MARK: - Checkpoint Prompts
    
    /// Determine which checkpoint milestones should show prompts
    func activeCheckpointPrompts(program: Program, habits: [Habit]) -> [Milestone] {
        let totalQuantity = totalAccumulatedQuantity(program: program, habits: habits)
        let milestones = (program.milestones ?? [])
            .filter { !$0.isCompleted }
            .filter { $0.nodeType == .checkpoint || $0.nodeType == .capstone }
            .sorted { $0.order < $1.order }
        
        // Return checkpoints where accumulated quantity >= signal
        return milestones.filter { totalQuantity >= $0.signal }
    }
    
    /// Get the first pending checkpoint prompt (most relevant)
    func firstPendingCheckpoint(program: Program, habits: [Habit]) -> Milestone? {
        activeCheckpointPrompts(program: program, habits: habits)
            .sorted { $0.order < $1.order }
            .first
    }
    
    // MARK: - Progress Calculation
    
    /// Calculate overall program progress percentage
    func programProgress(program: Program) -> Double {
        let milestones = program.milestones ?? []
        guard !milestones.isEmpty else { return 0 }
        
        let completed = milestones.filter { $0.isCompleted }.count
        return Double(completed) / Double(milestones.count)
    }
    
    /// Get milestones sorted by order
    func sortedMilestones(program: Program) -> [Milestone] {
        (program.milestones ?? []).sorted { $0.order < $1.order }
    }
    
    /// Get linked habits for a program
    func linkedHabits(program: Program, allHabits: [Habit]) -> [Habit] {
        allHabits.filter { program.linkedHabitIds.contains($0.id) }
    }
    
    // MARK: - Auto Milestone Unlock
    
    /// Check and unlock auto milestones based on accumulated quantity
    func checkAutoMilestones(program: Program, habits: [Habit], context: ModelContext) {
        let totalQuantity = totalAccumulatedQuantity(program: program, habits: habits)
        let autoMilestones = (program.milestones ?? [])
            .filter { !$0.isCompleted && $0.nodeType == .auto }
            .sorted { $0.order < $1.order }
        
        print("  [ProgramService] Total accumulated: \(totalQuantity)")
        print("  [ProgramService] Auto milestones to check: \(autoMilestones.count)")
        
        var unlockedAny = false
        for milestone in autoMilestones {
            print("  [ProgramService] Milestone '\(milestone.title)' - threshold: \(milestone.triggerValue), current: \(totalQuantity), met: \(totalQuantity >= milestone.triggerValue)")
            if totalQuantity >= milestone.triggerValue {
                milestone.isCompleted = true
                milestone.completedAt = Date()
                unlockedAny = true
                print("  [ProgramService] ✓ Unlocked auto milestone: \(milestone.title)")
            }
        }
        
        if unlockedAny {
            try? context.save()
        }
    }
    
    // MARK: - Stats
    
    /// Get program statistics
    func programStats(program: Program, habits: [Habit]) -> ProgramStats {
        let milestones = sortedMilestones(program: program)
        let completedMilestones = milestones.filter { $0.isCompleted }.count
        let totalMilestones = milestones.count
        
        let linkedHabits = self.linkedHabits(program: program, allHabits: habits)
        let totalQuantity = totalAccumulatedQuantity(program: program, habits: habits)
        
        return ProgramStats(
            completedMilestones: completedMilestones,
            totalMilestones: totalMilestones,
            totalQuantityAccumulated: totalQuantity,
            linkedHabitsCount: linkedHabits.count
        )
    }
}

// MARK: - Program Stats

struct ProgramStats {
    let completedMilestones: Int
    let totalMilestones: Int
    let totalQuantityAccumulated: Int
    let linkedHabitsCount: Int
    
    var progress: Double {
        guard totalMilestones > 0 else { return 0 }
        return Double(completedMilestones) / Double(totalMilestones)
    }
}
