import Foundation

// MARK: - Improved Markdown Schema Documentation
/*
 
 IMPROVED MARKDOWN SCHEMA FOR PROGRAMS
 =====================================
 
 The key insight: Programs don't define their own units - they inherit from linked habits.
 
 # Program Title
 
 > Goal/description text
 
 ## Linked Habits
 - Read 20 Pages (habit name - must match exactly)
 - Optional second habit name
 
 ## Milestones
 - [auto] First 100 pages | threshold: 100
 - [checkpoint] Book 1 complete | signal: 100 | prompt: "Ready to mark Book 1 done?"
 - [auto] 500 pages total | threshold: 500
 - [capstone] Book 10 complete | signal: 250 | prompt: "You've read 10 books!"
 
 ## Notes (optional)
 Additional context...
 
 =====================================
 
 HOW IT WORKS:
 
 1. HABIT CREATION:
    - User creates habit "Read 20 Pages"
    - Sets quantity per completion = 20
    - Sets unit = "pages"
 
 2. PROGRAM CREATION:
    - User pastes markdown with "Read 20 Pages" in Linked Habits section
    - Parser matches habit by name
    - Automatically links the habit to program
 
 3. COMPLETION FLOW:
    - User completes "Read 20 Pages" habit
    - Completion logs 20 pages
    - Program accumulates: 20 pages
    - Auto milestones unlock when threshold met
    - Checkpoint prompts appear when signal met
 
 =====================================
 
 EXAMPLE MARKDOWN:
 
 # Read 10 Books
 
 > Build a deep reading habit and complete 10 books across any genre.
 
 ## Linked Habits
 - Read 20 Pages
 
 ## Milestones
 - [auto] First 100 pages | threshold: 100
 - [checkpoint] Book 1 complete | signal: 100 | prompt: "You've logged ~100 pages. Ready to mark Book 1 done?"
 - [auto] 500 pages total | threshold: 500
 - [checkpoint] Book 2 complete | signal: 250 | prompt: "Looks like you've finished another book!"
 - [auto] 1,000 pages total | threshold: 1000
 - [checkpoint] Book 3 complete | signal: 300
 - [auto] 1,500 pages total | threshold: 1500
 - [checkpoint] Books 4-7 | signal: 250
 - [auto] 3,000 pages total | threshold: 3000
 - [capstone] Book 10 complete | signal: 250 | prompt: "You've read 10 books. Mark the finish line!"
 
 ## Notes
 Chapters vary in length so book completions are always user-confirmed.
 
 */

// MARK: - Improved Markdown Program Parser

class ImprovedMarkdownProgramParser {
    static let shared = ImprovedMarkdownProgramParser()
    
    private init() {}
    
    /// Parse markdown and resolve linked habits by name
    func parse(_ markdown: String, availableHabits: [Habit]) -> ParsedProgramWithHabits {
        var title = ""
        var goal = ""
        var linkedHabitNames: [String] = []
        var milestones: [ParsedMilestone] = []
        var notes: String?
        
        let lines = markdown.components(separatedBy: .newlines)
        var currentSection: Section = .header
        var goalLines: [String] = []
        var notesLines: [String] = []
        
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            
            if trimmed.hasPrefix("## ") {
                let sectionName = trimmed.dropFirst(3).lowercased()
                if sectionName == "linked habits" || sectionName == "habits" {
                    currentSection = .linkedHabits
                } else if sectionName == "milestones" {
                    currentSection = .milestones
                } else if sectionName == "notes" {
                    currentSection = .notes
                }
                continue
            }
            
            switch currentSection {
            case .header:
                if trimmed.hasPrefix("# ") {
                    title = String(trimmed.dropFirst(2))
                } else if trimmed.hasPrefix("> ") {
                    goalLines.append(String(trimmed.dropFirst(2)))
                }
                
            case .linkedHabits:
                if trimmed.hasPrefix("- ") {
                    let habitName = String(trimmed.dropFirst(2))
                    linkedHabitNames.append(habitName)
                }
                
            case .milestones:
                if let milestone = parseMilestoneLine(trimmed) {
                    milestones.append(milestone)
                }
                
            case .notes:
                if !trimmed.isEmpty {
                    notesLines.append(trimmed)
                }
            }
        }
        
        goal = goalLines.joined(separator: " ")
        notes = notesLines.isEmpty ? nil : notesLines.joined(separator: " ")
        
        // Resolve habit names to IDs
        let resolvedHabits = linkedHabitNames.compactMap { name in
            availableHabits.first { $0.name.lowercased() == name.lowercased() }
        }
        
        // Determine unit from first linked habit
        let unit = resolvedHabits.first?.quantityPerCompletion == 1 ? "times" : "units"
        
        return ParsedProgramWithHabits(
            title: title,
            goal: goal,
            linkedHabits: resolvedHabits,
            milestones: milestones,
            notes: notes
        )
    }
    
    private enum Section {
        case header
        case linkedHabits
        case milestones
        case notes
    }
    
    private func parseMilestoneLine(_ line: String) -> ParsedMilestone? {
        guard line.hasPrefix("- [") else { return nil }
        
        var nodeType: MilestoneNodeType = .auto
        if line.hasPrefix("- [auto]") {
            nodeType = .auto
        } else if line.hasPrefix("- [checkpoint]") {
            nodeType = .checkpoint
        } else if line.hasPrefix("- [capstone]") {
            nodeType = .capstone
        } else {
            return nil
        }
        
        let afterBracket = line.drop { $0 != "]" }.dropFirst().trimmingCharacters(in: .whitespaces)
        let components = afterBracket.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        
        let title = components.first ?? ""
        
        var threshold: Int?
        var signal: Int?
        var promptText: String?
        
        for component in components.dropFirst() {
            let parts = component.split(separator: ":", maxSplits: 1)
            guard parts.count == 2 else { continue }
            
            let key = parts[0].trimmingCharacters(in: .whitespaces).lowercased()
            let value = parts[1].trimmingCharacters(in: .whitespaces)
            
            switch key {
            case "threshold":
                threshold = Int(value.replacingOccurrences(of: ",", with: ""))
            case "signal":
                signal = Int(value.replacingOccurrences(of: ",", with: ""))
            case "prompt":
                var prompt = value
                if prompt.hasPrefix("\"") { prompt.removeFirst() }
                if prompt.hasSuffix("\"") { prompt.removeLast() }
                promptText = prompt
            default:
                break
            }
        }
        
        if nodeType == .auto && threshold == nil {
            let numbers = title.components(separatedBy: CharacterSet.decimalDigits.inverted)
                .compactMap { Int($0) }
            threshold = numbers.first
        }
        
        return ParsedMilestone(
            title: title,
            nodeType: nodeType,
            threshold: threshold,
            signal: signal,
            promptText: promptText
        )
    }
    
    /// Create program from parsed data
    func createProgram(from parsed: ParsedProgramWithHabits) -> Program {
        let program = Program(
            title: parsed.title,
            goal: parsed.goal,
            markdown: "",
            linkedHabitIds: parsed.linkedHabits.map { $0.id }
        )
        
        for (index, parsedMilestone) in parsed.milestones.enumerated() {
            let milestone = Milestone(
                program: program,
                title: parsedMilestone.title,
                triggerType: parsedMilestone.nodeType == .auto ? .threshold : .manual,
                triggerValue: parsedMilestone.threshold ?? parsedMilestone.signal ?? 0,
                order: index,
                details: nil,
                nodeType: parsedMilestone.nodeType,
                signal: parsedMilestone.signal ?? 0,
                promptText: parsedMilestone.promptText,
                color: nil
            )
            program.milestones?.append(milestone)
        }
        
        return program
    }
}

// MARK: - Parsed Program with Habits

struct ParsedProgramWithHabits {
    let title: String
    let goal: String
    let linkedHabits: [Habit]
    let milestones: [ParsedMilestone]
    let notes: String?
}
