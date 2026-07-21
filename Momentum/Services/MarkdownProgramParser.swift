import Foundation

// MARK: - Parsed Program

struct ParsedProgram {
    var title: String
    var goal: String
    var habitName: String?
    var unit: String?
    var cadence: String?
    var color: String?
    var milestones: [ParsedMilestone]
    var notes: String?
}

struct ParsedMilestone {
    var title: String
    var nodeType: MilestoneNodeType
    var threshold: Int?
    var signal: Int?
    var promptText: String?
}

// MARK: - Markdown Program Parser

class MarkdownProgramParser {
    static let shared = MarkdownProgramParser()
    
    private init() {}
    
    /// Parse markdown text into a ParsedProgram
    func parse(_ markdown: String) -> ParsedProgram {
        var title = ""
        var goal = ""
        var habitName: String?
        var unit: String?
        var cadence: String?
        var color: String?
        var milestones: [ParsedMilestone] = []
        var notes: String?
        
        let lines = markdown.components(separatedBy: .newlines)
        var currentSection: Section = .header
        var goalLines: [String] = []
        var notesLines: [String] = []
        
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            
            // Detect section headers
            if trimmed.hasPrefix("## ") {
                let sectionName = trimmed.dropFirst(3).lowercased()
                if sectionName == "config" {
                    currentSection = .config
                } else if sectionName == "milestones" {
                    currentSection = .milestones
                } else if sectionName == "notes" {
                    currentSection = .notes
                }
                continue
            }
            
            // Parse based on current section
            switch currentSection {
            case .header:
                // First # is title
                if trimmed.hasPrefix("# ") {
                    title = String(trimmed.dropFirst(2))
                } else if trimmed.hasPrefix("> ") {
                    // Blockquote is goal
                    goalLines.append(String(trimmed.dropFirst(2)))
                } else if !trimmed.isEmpty && title.isEmpty == false {
                    // Additional lines before sections
                    if trimmed.hasPrefix(">") {
                        goalLines.append(String(trimmed.dropFirst(2)))
                    }
                }
                
            case .config:
                parseConfigLine(trimmed, habitName: &habitName, unit: &unit, cadence: &cadence, color: &color)
                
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
        
        // Join goal lines
        goal = goalLines.joined(separator: " ")
        notes = notesLines.isEmpty ? nil : notesLines.joined(separator: " ")
        
        return ParsedProgram(
            title: title,
            goal: goal,
            habitName: habitName,
            unit: unit,
            cadence: cadence,
            color: color,
            milestones: milestones,
            notes: notes
        )
    }
    
    // MARK: - Line Parsing
    
    private enum Section {
        case header
        case config
        case milestones
        case notes
    }
    
    private func parseConfigLine(_ line: String, habitName: inout String?, unit: inout String?, cadence: inout String?, color: inout String?) {
        let parts = line.split(separator: ":", maxSplits: 1)
        guard parts.count == 2 else { return }
        
        let key = parts[0].trimmingCharacters(in: .whitespaces).lowercased()
        let value = parts[1].trimmingCharacters(in: .whitespaces)
        
        switch key {
        case "habit":
            habitName = value
        case "unit":
            unit = value
        case "cadence":
            cadence = value
        case "color":
            color = value
        default:
            break
        }
    }
    
    private func parseMilestoneLine(_ line: String) -> ParsedMilestone? {
        // Must start with - [type]
        guard line.hasPrefix("- [") else { return nil }
        
        // Extract node type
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
        
        // Extract title and attributes
        let afterBracket = line.drop { $0 != "]" }.dropFirst().trimmingCharacters(in: .whitespaces)
        
        // Split by | for attributes
        let components = afterBracket.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        
        // First component is title
        let title = components.first ?? ""
        
        // Parse attributes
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
                // Remove surrounding quotes if present
                var prompt = value
                if prompt.hasPrefix("\"") { prompt.removeFirst() }
                if prompt.hasSuffix("\"") { prompt.removeLast() }
                promptText = prompt
            default:
                break
            }
        }
        
        // For auto milestones, threshold defaults to title number if not specified
        if nodeType == .auto && threshold == nil {
            // Try to extract number from title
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
    
    // MARK: - Create Program
    
    /// Create a Program with Milestones from parsed markdown
    func createProgram(from parsed: ParsedProgram, linkedHabitIds: [UUID] = []) -> Program {
        let program = Program(
            title: parsed.title,
            goal: parsed.goal,
            markdown: "", // Don't store the original markdown
            linkedHabitIds: linkedHabitIds
        )
        
        // Create milestones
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
                color: parsed.color
            )
            program.milestones?.append(milestone)
        }
        
        return program
    }
}
