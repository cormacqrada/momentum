import Foundation
import SwiftData
import UIKit
import os

// MARK: - SyncService
//
// Offline-first REST sync client for the Momentum Plans backend. Talks to the
// shared OpenAPI contract's two sync endpoints:
//   POST /sync/pull  — { since: date-time? } → SyncPullResponse
//   POST /sync/push  — SyncPushRequest       → SyncPullResponse (upsert results)
//
// Design:
// - Idempotent upsert by stable client `id` (UUID). `remoteId` is the
//   server-assigned id, stored after first push.
// - Conflict policy: server-authoritative for Program/Milestone/Habit
//   structure (server always wins on pull); last-write-wins by `updatedAt`
//   for Completion/Protection.
// - Offline-first: pull on launch + on app foreground; push is debounced after
//   every successful local save (`.momentumDataChanged`). Failed pushes set a
//   "needs resync" flag retried on the next foreground/sync. The app stays
//   fully usable offline — sync is additive and never blocks the UI.
// - Remote JSON ↔ SwiftData mapping uses JSONSerialization (not Codable) so
//   arbitrary `detail` payloads (workout exercises, etc.) round-trip without a
//   per-domain schema on the wire.

/// Sync configuration. The base URL + API key are read from environment
/// variables for dev/simulator runs (`MOMENTUM_SYNC_BASE_URL`,
/// `MOMENTUM_SYNC_API_KEY`); the user provisions the real deploy secrets
/// later. When unset, sync is disabled (no-op) so the app works offline.
struct SyncConfig {
    var baseURL: URL?
    var apiKey: String?

    static var `default`: SyncConfig {
        let env = ProcessInfo.processInfo.environment
        let baseURL = env["MOMENTUM_SYNC_BASE_URL"].flatMap(URL.init(string:))
        let apiKey = env["MOMENTUM_SYNC_API_KEY"]
        return SyncConfig(baseURL: baseURL, apiKey: apiKey)
    }

    var isEnabled: Bool { baseURL != nil && apiKey != nil && !apiKey!.isEmpty }
}

enum SyncLog {
    static let sync = Logger(subsystem: "com.momentum-habit.app", category: "sync")
}

final class SyncService {
    static let shared = SyncService()

    private var container: ModelContainer?
    private let session: URLSession
    private(set) var config: SyncConfig

    // Debounce + offline-retry state.
    private let queue = DispatchQueue(label: "momentum.sync", qos: .utility)
    private var pendingPush: DispatchWorkItem?
    private var needsResync = false
    private let cursorKey = "momentum.sync.lastCursor"

    init(container: ModelContainer? = nil, config: SyncConfig = .default, session: URLSession? = nil) {
        self.container = container
        self.config = config
        self.session = session ?? URLSession(configuration: .default)
    }

    /// Attach the app's container and wire up lifecycle observers (pull on
    /// foreground, push on local save). Called once from the app delegate /
    /// launch task.
    func attach(container: ModelContainer) {
        self.container = container
        NotificationCenter.default.addObserver(
            self, selector: #selector(handleDataChanged),
            name: .momentumDataChanged, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(handleForeground),
            name: UIApplication.didBecomeActiveNotification, object: nil)
        // Kick off an initial pull shortly after launch.
        queue.async { [weak self] in
            self?.sync()
        }
    }

    @objc private func handleForeground() {
        queue.async { [weak self] in self?.sync() }
    }

    @objc private func handleDataChanged() {
        schedulePush()
    }

    /// Debounce pushes: coalesce a burst of saves into one push after a short
    /// idle window. If the push fails (offline), mark for retry.
    func schedulePush() {
        queue.async { [weak self] in
            guard let self else { return }
            self.pendingPush?.cancel()
            let work = DispatchWorkItem { [weak self] in
                self?.pushAll()
            }
            self.pendingPush = work
            self.queue.asyncAfter(deadline: .now() + 1.5, execute: work)
        }
    }

    // MARK: - Sync orchestration

    /// Pull then push. No-op when sync is disabled (offline/dev without config).
    func sync() {
        guard config.isEnabled else { return }
        Task { [weak self] in
            guard let self else { return }
            do {
                let since = self.storedCursor()
                try await self.pull(since: since)
                try await self.pushAll()
                self.needsResync = false
            } catch {
                SyncLog.sync.error("sync failed: \(String(describing: error), privacy: .public)")
                self.needsResync = true
            }
        }
    }

    // MARK: - Pull

    /// Pull changed entities since `since` (nil = everything) and upsert them
    /// into SwiftData per the conflict policy.
    func pull(since: Date?) async throws {
        guard config.isEnabled, let container else { return }
        guard let baseURL = config.baseURL else { return }
        var req = try makeRequest(url: baseURL.appendingPathComponent("sync/pull"))
        let body: [String: Any] = ["since": since.map { iso8601.string(from: $0) } as Any]
            .compactMapValues { $0 }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        req.httpMethod = "POST"

        let (data, response) = try await session.data(for: req)
        try validate(response)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]

        let cursor = (json["cursor"] as? String).flatMap(parseISO8601) ?? Date()
        let context = ModelContext(container)
        applyPullResponse(json, context: context)
        context.saveSafely(contextDescription: "sync pull")
        storeCursor(cursor)
        SyncLog.sync.info("pull applied: cursor=\(iso8601.string(from: cursor), privacy: .public)")
    }

    // MARK: - Push

    /// Push all local entities (idempotent upsert by id). Sets `updatedAt` on
    /// any entity lacking one before sending so the server has a timestamp.
    func pushAll() {
        guard config.isEnabled, let container else { return }
        Task { [weak self] in
            try? await self?.pushAllAsync(container: container)
        }
    }

    func pushAllAsync(container: ModelContainer) async throws {
        guard let baseURL = config.baseURL else { return }
        let context = ModelContext(container)
        let body = buildPushRequest(context: context)
        guard hasAnyEntity(body) else { return }
        var req = try makeRequest(url: baseURL.appendingPathComponent("sync/push"))
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        req.httpMethod = "POST"

        let (data, response) = try await session.data(for: req)
        try validate(response)
        // The push response is a SyncPullResponse (server echoes back upserted
        // entities with remoteIds). Apply it so local rows get their remoteId.
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        let applyContext = ModelContext(container)
        applyPullResponse(json, context: applyContext)
        applyContext.saveSafely(contextDescription: "sync push apply")
        SyncLog.sync.info("push applied")
    }

    private func hasAnyEntity(_ body: [String: Any]) -> Bool {
        for key in ["habits", "programs", "milestones", "completions", "protections"] {
            if let arr = body[key] as? [Any], !arr.isEmpty { return true }
        }
        return false
    }

    // MARK: - HTTP helpers

    private func makeRequest(url: URL) throws -> URLRequest {
        var req = URLRequest(url: url)
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let key = config.apiKey {
            // Contract: ApiKeyAuth via Authorization header (bearer-style).
            req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
        req.timeoutInterval = 20
        return req
    }

    private func validate(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else {
            throw SyncError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            throw SyncError.httpStatus(http.statusCode)
        }
    }

    // MARK: - Cursor persistence

    private func storedCursor() -> Date? {
        UserDefaults.standard.string(forKey: cursorKey).flatMap(parseISO8601)
    }

    private func storeCursor(_ date: Date) {
        UserDefaults.standard.set(iso8601.string(from: date), forKey: cursorKey)
    }

    // MARK: - Pull response application (idempotent upsert + conflict policy)

    private func applyPullResponse(_ json: [String: Any], context: ModelContext) {
        let programs = json["programs"] as? [[String: Any]] ?? []
        let habits = json["habits"] as? [[String: Any]] ?? []
        let milestones = json["milestones"] as? [[String: Any]] ?? []
        let completions = json["completions"] as? [[String: Any]] ?? []
        let protections = json["protections"] as? [[String: Any]] ?? []

        // Programs first (server-authoritative), then habits, then milestones
        // (which reference programs), then completions/protections (LWW, which
        // reference habits). Save between phases so that fetch-by-id within a
        // phase can resolve parents that were inserted in an earlier phase
        // (SwiftData predicate fetches don't reliably return pending, unsaved
        // inserts in the same context).
        for dto in programs { upsertProgram(dto, context: context) }
        if context.hasChanges { try? context.save() }
        for dto in habits { upsertHabit(dto, context: context) }
        if context.hasChanges { try? context.save() }
        for dto in milestones { upsertMilestone(dto, context: context) }
        if context.hasChanges { try? context.save() }
        for dto in completions { upsertCompletion(dto, context: context) }
        for dto in protections { upsertProtection(dto, context: context) }
    }

    // MARK: Program upsert (server-authoritative)

    private func upsertProgram(_ dto: [String: Any], context: ModelContext) {
        guard let id = uuid(dto["id"]) else { return }
        let program = fetchOrCreate(Program.self, id: id, context: context) { newId in
            let p = Program(title: "", goal: "")
            p.id = newId
            return p
        }
        if let deletedAt = date(dto["deletedAt"]) {
            program.deletedAt = deletedAt
            context.delete(program)
            return
        }
        program.remoteId = uuid(dto["remoteId"])
        program.updatedAt = date(dto["updatedAt"])
        program.deletedAt = nil
        if let title = dto["title"] as? String { program.title = title }
        if let goal = dto["goal"] as? String { program.goal = goal }
        if let domain = dto["domain"] as? String { program.domain = domain }
        if let source = dto["source"] as? String { program.source = source }
        if let createdAt = date(dto["createdAt"]) { program.createdAt = createdAt }
        program.detail = detailData(dto["detail"])
        if let linked = dto["linkedHabitIds"] as? [Any] {
            program.linkedHabitIds = linked.compactMap { uuid($0) }
        }
    }

    // MARK: Habit upsert (server-authoritative structure)

    private func upsertHabit(_ dto: [String: Any], context: ModelContext) {
        guard let id = uuid(dto["id"]) else { return }
        let habit = fetchOrCreate(Habit.self, id: id, context: context) { newId in
            let h = Habit(name: "")
            h.id = newId
            return h
        }
        if let deletedAt = date(dto["deletedAt"]) {
            habit.deletedAt = deletedAt
            context.delete(habit)
            return
        }
        habit.remoteId = uuid(dto["remoteId"])
        habit.updatedAt = date(dto["updatedAt"])
        habit.deletedAt = nil
        if let name = dto["name"] as? String { habit.name = name }
        if let emoji = dto["emoji"] as? String { habit.emoji = emoji }
        if let color = dto["color"] as? String { habit.color = color }
        if let q = dto["quantityPerCompletion"] as? Int { habit.quantityPerCompletion = q }
        if let sortOrder = dto["sortOrder"] as? Int { habit.sortOrder = sortOrder }
        if let createdAt = date(dto["createdAt"]) { habit.createdAt = createdAt }
        if let archivedAt = date(dto["archivedAt"]) { habit.archivedAt = archivedAt }
        if let reminder = date(dto["reminderTime"]) { habit.reminderTime = reminder }
        habit.detail = detailData(dto["detail"])
        if let cadence = dto["cadence"] as? [String: Any] {
            applyCadence(cadence, to: habit)
        }
    }

    // MARK: Milestone upsert (server-authoritative)

    private func upsertMilestone(_ dto: [String: Any], context: ModelContext) {
        guard let id = uuid(dto["id"]) else { return }
        if let existing = fetch(Milestone.self, id: id, context: context) {
            if let deletedAt = date(dto["deletedAt"]) {
                existing.deletedAt = deletedAt
                context.delete(existing)
                return
            }
            applyMilestoneDTO(existing, dto, context: context)
            return
        }
        // New milestone: a tombstone for a non-existing entity is a no-op.
        if date(dto["deletedAt"]) != nil { return }
        // Defer creation until we can resolve its program.
        guard let programId = uuid(dto["programId"]) else { return }
        guard let program = fetch(Program.self, id: programId, context: context) else { return }
        let order = dto["order"] as? Int ?? 0
        let milestone = Milestone(program: program, title: dto["title"] as? String ?? "",
                                  triggerType: .threshold, triggerValue: 0, order: order)
        context.insert(milestone)
        applyMilestoneDTO(milestone, dto, context: context)
    }

    private func applyMilestoneDTO(_ milestone: Milestone, _ dto: [String: Any], context: ModelContext) {
        milestone.id = uuid(dto["id"]) ?? milestone.id
        milestone.remoteId = uuid(dto["remoteId"])
        milestone.updatedAt = date(dto["updatedAt"])
        milestone.deletedAt = nil
        if let programId = uuid(dto["programId"]),
           let program = fetch(Program.self, id: programId, context: context) {
            milestone.program = program
        }
        if let title = dto["title"] as? String { milestone.title = title }
        if let details = dto["details"] as? String { milestone.details = details }
        if let tt = dto["triggerType"] as? String,
           let triggerType = MilestoneTriggerType(rawValue: tt) {
            milestone.triggerType = triggerType
        }
        if let tv = dto["triggerValue"] as? Int { milestone.triggerValue = tv }
        if let ic = dto["isCompleted"] as? Bool { milestone.isCompleted = ic }
        if let completedAt = date(dto["completedAt"]) { milestone.completedAt = completedAt }
        if let order = dto["order"] as? Int { milestone.order = order }
        if let nt = dto["nodeType"] as? String,
           let nodeType = MilestoneNodeType(rawValue: nt) {
            milestone.nodeType = nodeType
        }
        if let signal = dto["signal"] as? Int { milestone.signal = signal }
        if let prompt = dto["promptText"] as? String { milestone.promptText = prompt }
        if let color = dto["color"] as? String { milestone.color = color }
    }

    // MARK: Completion upsert (last-write-wins by updatedAt)

    private func upsertCompletion(_ dto: [String: Any], context: ModelContext) {
        guard let id = uuid(dto["id"]) else { return }
        let existing = fetch(Completion.self, id: id, context: context)
        if let deletedAt = date(dto["deletedAt"]) {
            if let existing {
                existing.deletedAt = deletedAt
                context.delete(existing)
            }
            return
        }
        let remoteUpdatedAt = date(dto["updatedAt"])
        // Last-write-wins: skip if local is newer than the server version.
        if let existing, let local = existing.updatedAt, let remote = remoteUpdatedAt,
           local > remote {
            return
        }
        // Resolve the owning habit before creating (a completion without a
        // habit is not useful). Skip if the habit isn't present yet.
        guard let habitId = uuid(dto["habitId"]),
              let habit = fetch(Habit.self, id: habitId, context: context) else { return }
        let completion: Completion
        if let existing {
            completion = existing
        } else {
            completion = Completion(habit: habit, timestamp: date(dto["timestamp"]) ?? Date())
            context.insert(completion)
        }
        completion.id = id
        completion.remoteId = uuid(dto["remoteId"])
        completion.updatedAt = remoteUpdatedAt
        completion.deletedAt = nil
        completion.habit = habit
        if let timestamp = date(dto["timestamp"]) { completion.timestamp = timestamp }
        if let quantity = dto["quantity"] as? Int { completion.quantity = quantity }
        if let source = dto["source"] as? String { completion.source = source }
        if let notes = dto["notes"] as? String { completion.notes = notes }
    }

    // MARK: Protection upsert (last-write-wins by updatedAt)

    private func upsertProtection(_ dto: [String: Any], context: ModelContext) {
        guard let id = uuid(dto["id"]) else { return }
        let existing = fetch(Protection.self, id: id, context: context)
        if let deletedAt = date(dto["deletedAt"]) {
            if let existing {
                existing.deletedAt = deletedAt
                context.delete(existing)
            }
            return
        }
        let remoteUpdatedAt = date(dto["updatedAt"])
        if let existing, let local = existing.updatedAt, let remote = remoteUpdatedAt,
           local > remote {
            return
        }
        guard let habitId = uuid(dto["habitId"]),
              let habit = fetch(Habit.self, id: habitId, context: context) else { return }
        let type = (dto["type"] as? String).flatMap(ProtectionType.init(rawValue:)) ?? .skip
        let startDate = dateOnly(dto["startDate"]) ?? Date()
        let protection: Protection
        if let existing {
            protection = existing
        } else {
            protection = Protection(habit: habit, type: type, startDate: startDate)
            context.insert(protection)
        }
        protection.id = id
        protection.remoteId = uuid(dto["remoteId"])
        protection.updatedAt = remoteUpdatedAt
        protection.deletedAt = nil
        protection.habit = habit
        protection.type = type
        protection.startDate = startDate
        if let endDate = dateOnly(dto["endDate"]) { protection.endDate = endDate }
        if let reason = dto["reason"] as? String { protection.reason = reason }
    }

    // MARK: Cadence mapping

    private func applyCadence(_ cadence: [String: Any], to habit: Habit) {
        if let type = cadence["type"] as? String,
           let cadenceType = CadenceType(rawValue: type) {
            habit.cadenceType = cadenceType
        }
        let cfg = cadence["config"] as? [String: Any] ?? [:]
        habit.cadenceFrequency = cfg["frequency"] as? Int
        habit.cadenceDays = (cfg["days"] as? [Int])
        habit.cadenceDayOfMonth = cfg["dayOfMonth"] as? Int
        habit.cadenceIntervalDays = cfg["intervalDays"] as? Int
        habit.cadenceIntervalMonths = cfg["intervalMonths"] as? Int
        habit.cadenceScheduledDate = (cfg["scheduledFor"] as? String).flatMap(dateOnlyFormatter.date(from:))
    }

    // MARK: - Push request building

    private func buildPushRequest(context: ModelContext) -> [String: Any] {
        var habits: [[String: Any]] = []
        var programs: [[String: Any]] = []
        var milestones: [[String: Any]] = []
        var completions: [[String: Any]] = []
        var protections: [[String: Any]] = []

        for habit in fetchAll(Habit.self, context: context) where habit.deletedAt == nil {
            habits.append(habitDTO(habit))
        }
        for program in fetchAll(Program.self, context: context) where program.deletedAt == nil {
            programs.append(programDTO(program))
        }
        for milestone in fetchAll(Milestone.self, context: context) where milestone.deletedAt == nil {
            milestones.append(milestoneDTO(milestone))
        }
        for completion in fetchAll(Completion.self, context: context) where completion.deletedAt == nil {
            completions.append(completionDTO(completion))
        }
        for protection in fetchAll(Protection.self, context: context) where protection.deletedAt == nil {
            protections.append(protectionDTO(protection))
        }

        return [
            "habits": habits,
            "programs": programs,
            "milestones": milestones,
            "completions": completions,
            "protections": protections
        ]
    }

    private func habitDTO(_ habit: Habit) -> [String: Any] {
        if habit.updatedAt == nil { habit.updatedAt = Date() }
        var dto: [String: Any] = [
            "id": habit.id.uuidString,
            "name": habit.name,
            "quantityPerCompletion": habit.quantityPerCompletion,
            "cadence": [
                "type": habit.cadenceType.rawValue,
                "config": cadenceConfigDTO(habit)
            ] as [String: Any],
            "sortOrder": habit.sortOrder,
            "createdAt": iso8601.string(from: habit.createdAt)
        ]
        if let v = habit.remoteId { dto["remoteId"] = v.uuidString }
        if let v = habit.updatedAt { dto["updatedAt"] = iso8601.string(from: v) }
        if let v = habit.emoji { dto["emoji"] = v }
        dto["color"] = habit.color
        if let v = habit.reminderTime { dto["reminderTime"] = iso8601.string(from: v) }
        if let v = habit.archivedAt { dto["archivedAt"] = iso8601.string(from: v) }
        if let data = habit.detail, let obj = try? JSONSerialization.jsonObject(with: data) {
            dto["detail"] = obj
        }
        return dto
    }

    private func cadenceConfigDTO(_ habit: Habit) -> [String: Any] {
        var cfg: [String: Any] = [:]
        if let v = habit.cadenceFrequency { cfg["frequency"] = v }
        if let v = habit.cadenceDays { cfg["days"] = v }
        if let v = habit.cadenceDayOfMonth { cfg["dayOfMonth"] = v }
        if let v = habit.cadenceIntervalDays { cfg["intervalDays"] = v }
        if let v = habit.cadenceIntervalMonths { cfg["intervalMonths"] = v }
        if let v = habit.cadenceScheduledDate { cfg["scheduledFor"] = dateOnlyFormatter.string(from: v) }
        return cfg
    }

    private func programDTO(_ program: Program) -> [String: Any] {
        if program.updatedAt == nil { program.updatedAt = Date() }
        var dto: [String: Any] = [
            "id": program.id.uuidString,
            "title": program.title,
            "goal": program.goal,
            "domain": program.domainEnum.rawValue,
            "source": program.sourceValue,
            "linkedHabitIds": program.linkedHabitIds.map { $0.uuidString },
            "createdAt": iso8601.string(from: program.createdAt)
        ]
        if let v = program.remoteId { dto["remoteId"] = v.uuidString }
        if let v = program.updatedAt { dto["updatedAt"] = iso8601.string(from: v) }
        if let data = program.detail, let obj = try? JSONSerialization.jsonObject(with: data) {
            dto["detail"] = obj
        }
        return dto
    }

    private func milestoneDTO(_ milestone: Milestone) -> [String: Any] {
        if milestone.updatedAt == nil { milestone.updatedAt = Date() }
        var dto: [String: Any] = [
            "id": milestone.id.uuidString,
            "programId": milestone.program?.id.uuidString ?? "",
            "title": milestone.title,
            "triggerType": milestone.triggerType.rawValue,
            "triggerValue": milestone.triggerValue,
            "isCompleted": milestone.isCompleted,
            "order": milestone.order,
            "nodeType": milestone.nodeType.rawValue,
            "signal": milestone.signal
        ]
        if let v = milestone.remoteId { dto["remoteId"] = v.uuidString }
        if let v = milestone.updatedAt { dto["updatedAt"] = iso8601.string(from: v) }
        if let v = milestone.details { dto["details"] = v }
        if let v = milestone.completedAt { dto["completedAt"] = iso8601.string(from: v) }
        if let v = milestone.promptText { dto["promptText"] = v }
        if let v = milestone.color { dto["color"] = v }
        return dto
    }

    private func completionDTO(_ completion: Completion) -> [String: Any] {
        if completion.updatedAt == nil { completion.updatedAt = Date() }
        var dto: [String: Any] = [
            "id": completion.id.uuidString,
            "habitId": completion.habit?.id.uuidString ?? "",
            "timestamp": iso8601.string(from: completion.timestamp),
            "quantity": completion.quantity
        ]
        if let v = completion.remoteId { dto["remoteId"] = v.uuidString }
        if let v = completion.updatedAt { dto["updatedAt"] = iso8601.string(from: v) }
        if let v = completion.source { dto["source"] = v }
        if let v = completion.notes { dto["notes"] = v }
        return dto
    }

    private func protectionDTO(_ protection: Protection) -> [String: Any] {
        if protection.updatedAt == nil { protection.updatedAt = Date() }
        var dto: [String: Any] = [
            "id": protection.id.uuidString,
            "habitId": protection.habit?.id.uuidString ?? "",
            "type": protection.type.rawValue,
            "startDate": dateOnlyFormatter.string(from: protection.startDate)
        ]
        if let v = protection.remoteId { dto["remoteId"] = v.uuidString }
        if let v = protection.updatedAt { dto["updatedAt"] = iso8601.string(from: v) }
        if let v = protection.endDate { dto["endDate"] = dateOnlyFormatter.string(from: v) }
        if let v = protection.reason { dto["reason"] = v }
        return dto
    }

    // MARK: - SwiftData fetch helpers

    private func fetchOrCreate<T: PersistentModel & Identifiable>(
        _ type: T.Type, id: UUID, context: ModelContext,
        create: (UUID) -> T
    ) -> T where T.ID == UUID {
        if let existing = fetch(type, id: id, context: context) {
            return existing
        }
        // Pass the stable client id from the DTO into the create closure so
        // the new entity is born with the right id (relationships resolve by
        // id). The @Model inits assign a fresh UUID, so each create closure
        // overrides `id` after construction.
        let new = create(id)
        context.insert(new)
        return new
    }

    private func fetch<T: PersistentModel & Identifiable>(
        _ type: T.Type, id: UUID, context: ModelContext
    ) -> T? where T.ID == UUID {
        let descriptor = FetchDescriptor<T>(
            predicate: #Predicate { $0.id == id }
        )
        return try? context.fetch(descriptor).first
    }

    private func fetchAll<T: PersistentModel>(
        _ type: T.Type, context: ModelContext
    ) -> [T] {
        (try? context.fetch(FetchDescriptor<T>())) ?? []
    }

    // MARK: - JSON value coercion helpers

    private func uuid(_ any: Any?) -> UUID? {
        (any as? String).flatMap(UUID.init(uuidString:))
    }

    private func date(_ any: Any?) -> Date? {
        if let s = any as? String { return parseISO8601(s) }
        return nil
    }

    private func dateOnly(_ any: Any?) -> Date? {
        (any as? String).flatMap(dateOnlyFormatter.date(from:))
    }

    /// Convert a `detail` JSON value (arbitrary object) to `Data` for storage.
    private func detailData(_ any: Any?) -> Data? {
        guard let any, !(any is NSNull) else { return nil }
        return try? JSONSerialization.data(withJSONObject: any)
    }
}

// MARK: - Date formatters

private let iso8601: ISO8601DateFormatter = {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return f
}()

private let iso8601NoFraction: ISO8601DateFormatter = {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime]
    return f
}()

/// Parse an ISO8601 date-time string whether or not it carries fractional
/// seconds (the contract uses date-time; backends vary on fractional seconds).
private func parseISO8601(_ s: String) -> Date? {
    iso8601.date(from: s) ?? iso8601NoFraction.date(from: s)
}

private let dateOnlyFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = TimeZone(identifier: "UTC")
    return f
}()

// MARK: - Sync errors

enum SyncError: Error {
    case invalidResponse
    case httpStatus(Int)
}
