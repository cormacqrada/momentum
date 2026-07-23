#if DEBUG
import Foundation
import SwiftData

// MARK: - In-process mock sync server + test harness
//
// Validation for the iOS sync layer that does NOT depend on the backend-mcp
// child. A `URLProtocol` subclass stands up an in-process stub server that
// conforms to the shared OpenAPI contract, serving the workout-plan.json
// example shaped as a SyncPullResponse. The harness runs the full flow
// (pull → in-app completion → push → server-side completion → pull) against an
// in-memory SwiftData container and prints PASS/FAIL results.
//
// Triggered at launch when the env var `MOMENTUM_RUN_SYNC_TEST=1` is set, so
// `xcrun simctl launch --console-pty` captures the printed results.

// MARK: - Mock server state + URLProtocol

final class SyncMockServer: URLProtocol {
    /// Shared mutable state across per-request URLProtocol instances.
    static let state = MockState()

    final class MockState {
        // Stable ids/dates for the workout-plan.json example entities.
        let programId = UUID()
        let pushHabitId = UUID()
        let pullHabitId = UUID()
        let mobilityHabitId = UUID()
        let milestoneIds = [UUID(), UUID(), UUID()]
        let createdAt = Date()
        let iso = ISO8601DateFormatter()
        let dateOnly: DateFormatter = {
            let f = DateFormatter()
            f.dateFormat = "yyyy-MM-dd"
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = TimeZone(identifier: "UTC")
            return f
        }()

        // Recorded from push; injected into the next pull response.
        var pushedCompletionHabitIds: [UUID] = []
        var injectedServerCompletions: [[String: Any]] = []

        func isoString(_ d: Date) -> String {
            iso.string(from: d)
        }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let path = request.url?.path ?? ""
        let method = request.httpMethod ?? ""
        let client = self.client

        do {
            let body: [String: Any]
            let status: Int
            if path.hasSuffix("/sync/pull") && method == "POST" {
                body = pullResponse()
                status = 200
            } else if path.hasSuffix("/sync/push") && method == "POST" {
                body = pushResponse()
                status = 200
            } else {
                body = ["error": "not found"]
                status = 404
            }
            let data = try JSONSerialization.data(withJSONObject: body)
            let response = HTTPURLResponse(url: request.url!, statusCode: status,
                                           httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    // MARK: Pull response (workout-plan.json shaped as SyncPullResponse)

    private func pullResponse() -> [String: Any] {
        let s = SyncMockServer.state
        var completions = s.injectedServerCompletions
        // Echo any pushed completions back so they round-trip with remoteIds.
        completions.append(contentsOf: pushedCompletionEcho())
        return [
            "cursor": s.isoString(Date()),
            "programs": [programDTO()],
            "habits": [pushHabitDTO(), pullHabitDTO(), mobilityHabitDTO()],
            "milestones": milestoneDTOs(),
            "completions": completions,
            "protections": []
        ]
    }

    private func pushedCompletionEcho() -> [[String: Any]] {
        let s = SyncMockServer.state
        return s.pushedCompletionHabitIds.map { habitId in
            [
                "id": UUID().uuidString,
                "remoteId": UUID().uuidString,
                "habitId": habitId.uuidString,
                "timestamp": s.isoString(Date()),
                "quantity": 1,
                "source": "app",
                "updatedAt": s.isoString(Date())
            ] as [String: Any]
        }
    }

    private func programDTO() -> [String: Any] {
        let s = SyncMockServer.state
        return [
            "id": s.programId.uuidString,
            "remoteId": UUID().uuidString,
            "title": "4-Week Strength Foundations",
            "goal": "Build a consistent 3-day/week resistance training habit with progressive overload.",
            "domain": "workout",
            "source": "claude",
            "createdAt": s.isoString(s.createdAt),
            "updatedAt": s.isoString(s.createdAt),
            "linkedHabitIds": [s.pushHabitId, s.pullHabitId, s.mobilityHabitId].map { $0.uuidString },
            "detail": ["weeks": 4, "split": "push/pull/legs"] as [String: Any]
        ]
    }

    private func pushHabitDTO() -> [String: Any] {
        let s = SyncMockServer.state
        return [
            "id": s.pushHabitId.uuidString,
            "remoteId": UUID().uuidString,
            "name": "Push day",
            "emoji": "dumbbell.fill",
            "color": "#818cf8",
            "quantityPerCompletion": 1,
            "cadence": ["type": "specificDays", "config": ["days": [1, 3, 5]]] as [String: Any],
            "sortOrder": 0,
            "createdAt": s.isoString(s.createdAt),
            "updatedAt": s.isoString(s.createdAt),
            "detail": ["exercises": [
                ["name": "Bench press", "sets": 3, "reps": "5", "weight": "60kg", "restSeconds": 180],
                ["name": "Overhead press", "sets": 3, "reps": "8", "weight": "35kg", "restSeconds": 120],
                ["name": "Triceps pushdown", "sets": 3, "reps": "12", "weight": "25kg", "restSeconds": 90]
            ]] as [String: Any]
        ]
    }

    private func pullHabitDTO() -> [String: Any] {
        let s = SyncMockServer.state
        return [
            "id": s.pullHabitId.uuidString,
            "remoteId": UUID().uuidString,
            "name": "Pull day",
            "emoji": "figure.strengthtraining.traditional",
            "color": "#34d399",
            "quantityPerCompletion": 1,
            "cadence": ["type": "specificDays", "config": ["days": [2, 4]]] as [String: Any],
            "sortOrder": 1,
            "createdAt": s.isoString(s.createdAt),
            "updatedAt": s.isoString(s.createdAt),
            "detail": ["exercises": [
                ["name": "Deadlift", "sets": 3, "reps": "5", "weight": "80kg", "restSeconds": 180],
                ["name": "Pull-ups", "sets": 3, "reps": "8", "weight": "bodyweight", "restSeconds": 120]
            ]] as [String: Any]
        ]
    }

    private func mobilityHabitDTO() -> [String: Any] {
        let s = SyncMockServer.state
        return [
            "id": s.mobilityHabitId.uuidString,
            "remoteId": UUID().uuidString,
            "name": "Mobility assessment",
            "emoji": "figure.yoga",
            "color": "#fbbf24",
            "quantityPerCompletion": 1,
            "cadence": ["type": "oneTime", "config": ["scheduledFor": "2026-07-27"] as [String: Any]] as [String: Any],
            "sortOrder": 2,
            "createdAt": s.isoString(s.createdAt),
            "updatedAt": s.isoString(s.createdAt),
            "detail": ["exercises": [
                ["name": "Movement screen", "sets": 1, "reps": "1", "weight": NSNull(), "restSeconds": 0]
            ]] as [String: Any]
        ]
    }

    private func milestoneDTOs() -> [[String: Any]] {
        let s = SyncMockServer.state
        return [
            [
                "id": s.milestoneIds[0].uuidString, "remoteId": UUID().uuidString,
                "programId": s.programId.uuidString, "title": "First 3 sessions",
                "triggerType": "threshold", "triggerValue": 3, "isCompleted": false,
                "order": 0, "nodeType": "auto", "signal": 0, "updatedAt": s.isoString(s.createdAt)
            ],
            [
                "id": s.milestoneIds[1].uuidString, "remoteId": UUID().uuidString,
                "programId": s.programId.uuidString, "title": "Two weeks consistent",
                "triggerType": "manual", "triggerValue": 6, "isCompleted": false,
                "order": 1, "nodeType": "checkpoint", "signal": 6,
                "promptText": "You've trained 6 times — hit the two-week mark?",
                "updatedAt": s.isoString(s.createdAt)
            ],
            [
                "id": s.milestoneIds[2].uuidString, "remoteId": UUID().uuidString,
                "programId": s.programId.uuidString, "title": "Program complete",
                "triggerType": "manual", "triggerValue": 12, "isCompleted": false,
                "order": 2, "nodeType": "capstone", "signal": 12,
                "promptText": "12 sessions done. Finish strong!",
                "updatedAt": s.isoString(s.createdAt)
            ]
        ]
    }

    // MARK: Push response (echo upserted entities, assign remoteIds)

    private func pushResponse() -> [String: Any] {
        let s = SyncMockServer.state
        // URLSession may deliver the body via httpBodyStream instead of
        // httpBody; read both.
        let bodyData = request.httpBody ?? readBodyStream()
        guard let bodyData,
              let json = try? JSONSerialization.jsonObject(with: bodyData) as? [String: Any] else {
            return ["cursor": s.isoString(Date()), "programs": [], "habits": [],
                    "milestones": [], "completions": [], "protections": []]
        }
        // Record pushed completions (the key assertion for app → server).
        if let completions = json["completions"] as? [[String: Any]] {
            for c in completions {
                if let hid = c["habitId"] as? String, let uuid = UUID(uuidString: hid) {
                    s.pushedCompletionHabitIds.append(uuid)
                }
            }
        }
        // Echo everything back with remoteIds assigned (server upsert result).
        return [
            "cursor": s.isoString(Date()),
            "programs": assignRemoteIds(json["programs"]),
            "habits": assignRemoteIds(json["habits"]),
            "milestones": assignRemoteIds(json["milestones"]),
            "completions": assignRemoteIds(json["completions"]),
            "protections": assignRemoteIds(json["protections"])
        ]
    }

    private func assignRemoteIds(_ any: Any?) -> [[String: Any]] {
        guard let arr = any as? [[String: Any]] else { return [] }
        return arr.map { dto in
            var d = dto
            if d["remoteId"] == nil { d["remoteId"] = UUID().uuidString }
            return d
        }
    }

    /// Read the request body from the input stream (URLSession may use a
    /// stream instead of inline httpBody).
    private func readBodyStream() -> Data? {
        guard let stream = request.httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        let bufferSize = 4096
        var buffer = [UInt8](repeating: 0, count: bufferSize)
        while stream.hasBytesAvailable {
            let read = stream.read(&buffer, maxLength: bufferSize)
            if read > 0 {
                data.append(buffer, count: read)
            } else {
                break
            }
        }
        return data.isEmpty ? nil : data
    }
}

// MARK: - Test harness

enum SyncTestHarness {
    static func run() async {
        print("SYNC_TEST: === Momentum sync layer validation started ===")
        var passed = 0
        var failed = 0

        func check(_ name: String, _ condition: Bool, _ detail: String = "") {
            if condition {
                print("SYNC_TEST: PASS - \(name) \(detail)")
                passed += 1
            } else {
                print("SYNC_TEST: FAIL - \(name) \(detail)")
                failed += 1
            }
        }

        do {
            // Fresh in-memory store at SchemaV2.
            let schema = Schema(versionedSchema: SchemaV2.self)
            let config = ModelConfiguration(isStoredInMemoryOnly: true)
            let container = try ModelContainer(for: schema, configurations: config)

            // URLSession wired to the in-process mock URLProtocol.
            let urlConfig = URLSessionConfiguration.ephemeral
            urlConfig.protocolClasses = [SyncMockServer.self]
            let session = URLSession(configuration: urlConfig)

            let sync = SyncService(
                container: container,
                config: SyncConfig(baseURL: URL(string: "https://mock.local")!, apiKey: "test-key"),
                session: session
            )

            // --- Pull ---
            try await sync.pull(since: nil)

            let programs = fetchAll(Program.self, container: container)
            let habits = fetchAll(Habit.self, container: container)
            let milestones = fetchAll(Milestone.self, container: container)
            check("pull: program count = 1", programs.count == 1, "(got \(programs.count))")
            check("pull: habit count = 3", habits.count == 3, "(got \(habits.count))")
            check("pull: milestone count = 3", milestones.count == 3, "(got \(milestones.count))")

            let program = programs.first
            check("pull: program domain = workout", program?.domain == "workout", "(got \(program?.domain ?? "nil"))")
            check("pull: program title", program?.title == "4-Week Strength Foundations", "(got \(program?.title ?? "nil"))")
            check("pull: program has detail JSON", program?.detail != nil, "")

            let mobility = habits.first { $0.name == "Mobility assessment" }
            check("pull: oneTime Mobility habit exists", mobility != nil, "")
            check("pull: Mobility cadence = oneTime", mobility?.cadenceType == .oneTime, "(got \(mobility?.cadenceType.rawValue ?? "nil"))")
            let scheduledStr = mobility?.cadenceScheduledDate.map { SyncMockServer.state.dateOnly.string(from: $0) }
            check("pull: Mobility scheduledFor = 2026-07-27", scheduledStr == "2026-07-27", "(got \(scheduledStr ?? "nil"))")
            check("pull: Mobility has exercise detail", mobility?.workoutDetail?.exercises.count == 1, "")

            // --- In-app completion → push ---
            guard let pushHabit = habits.first(where: { $0.name == "Push day" }) else {
                check("push: Push day habit found", false, "")
                print("SYNC_TEST: SUMMARY: \(passed) passed, \(failed) failed")
                return
            }
            let ctx = ModelContext(container)
            guard let pushHabitRef = ctx.model(for: Habit.self, where: pushHabit.id) else {
                check("push: Push day habit found in context", false, "")
                print("SYNC_TEST: SUMMARY: \(passed) passed, \(failed) failed")
                return
            }
            let completion = Completion(habit: pushHabitRef, timestamp: Date(), quantity: 1, source: "app")
            ctx.insert(completion)
            pushHabitRef.completions = (pushHabitRef.completions ?? []) + [completion]
            ctx.saveSafely(contextDescription: "sync test: log completion")

            try await sync.pushAllAsync(container: container)

            let recorded = SyncMockServer.state.pushedCompletionHabitIds
            check("push: completion reached stub", recorded.contains(pushHabit.id),
                  "(stub saw \(recorded.count) completion(s))")

            // --- Server-side completion → pull back ---
            let pullHabitId = SyncMockServer.state.pullHabitId
            SyncMockServer.state.injectedServerCompletions = [
                [
                    "id": UUID().uuidString,
                    "remoteId": UUID().uuidString,
                    "habitId": pullHabitId.uuidString,
                    "timestamp": SyncMockServer.state.isoString(Date()),
                    "quantity": 1,
                    "source": "claude",
                    "notes": "Server-side check-off",
                    "updatedAt": SyncMockServer.state.isoString(Date())
                ] as [String: Any]
            ]

            try await sync.pull(since: nil)

            let pullHabit = fetchAll(Habit.self, container: container).first { $0.id == pullHabitId }
            let serverCompletion = pullHabit?.completions?.first { $0.notes == "Server-side check-off" }
            check("pull: server-side completion appeared in SwiftData", serverCompletion != nil, "")
            check("pull: server completion source = claude", serverCompletion?.source == "claude", "(got \(serverCompletion?.source ?? "nil"))")

        } catch {
            print("SYNC_TEST: ERROR - \(error)")
            failed += 1
        }

        print("SYNC_TEST: SUMMARY: \(passed) passed, \(failed) failed")
        print("SYNC_TEST: === validation finished ===")
    }
}

// MARK: - Harness SwiftData helpers

private func fetchAll<T: PersistentModel>(_ type: T.Type, container: ModelContainer) -> [T] {
    let ctx = ModelContext(container)
    return (try? ctx.fetch(FetchDescriptor<T>())) ?? []
}

private extension ModelContext {
    /// Fetch a single managed object by id (for wiring relationships in the
    /// harness without tripping @Model's per-context identity rules).
    func model<T: PersistentModel & Identifiable>(for type: T.Type, where id: UUID) -> T? where T.ID == UUID {
        let descriptor = FetchDescriptor<T>(predicate: #Predicate { $0.id == id })
        return try? self.fetch(descriptor).first
    }
}
#endif
