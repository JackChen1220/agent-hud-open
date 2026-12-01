import XCTest
import AgentHUDCore
@testable import AgentHUDDesktop

final class HubClientStatusTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let workBuddy = SourceStatus(id: "workbuddy", name: "WorkBuddy", detail: "Local sessions", state: .installed)

    @MainActor
    func testInstalledClientWithoutRecentSessionsKeepsAnIdleEntry() throws {
        let (store, defaults, domain) = try makeStore()
        defer { defaults.removePersistentDomain(forName: domain) }
        store.replace(report: UsageReport(generatedAt: now, snapshots: [], sessions: [session(ended: now.addingTimeInterval(-2 * 86400))]))
        XCTAssertTrue(HoverPanelView.sessionRows(store).shown.isEmpty)
        let row = try XCTUnwrap(HubClientStatusView.rows(store: store, sources: [workBuddy]).first)
        XCTAssertEqual(row.source.name, "WorkBuddy")
        XCTAssertEqual(row.running, 0, "An installed/open client is not a running session")
        XCTAssertEqual(row.recent, 0)
    }

    @MainActor
    func testRecentSessionsCountAndDisabledOrMissingClientsStayHidden() throws {
        let (store, defaults, domain) = try makeStore()
        defer { defaults.removePersistentDomain(forName: domain) }
        store.replace(report: UsageReport(generatedAt: now, snapshots: [], sessions: [session(ended: now.addingTimeInterval(-60))]))
        let row = try XCTUnwrap(HubClientStatusView.rows(store: store, sources: [workBuddy]).first)
        XCTAssertEqual(row.recent, 1)
        XCTAssertEqual(row.running, 0)
        XCTAssertTrue(HubClientStatusView.rows(store: store, sources: [workBuddy], focusVendor: "Codex").isEmpty)
        XCTAssertEqual(HubClientStatusView.rows(store: store, sources: [workBuddy], focusVendor: "WorkBuddy").count, 1)
        store.settings.update { $0.setLiveStatus(for: "WorkBuddy", enabled: false) }
        XCTAssertTrue(HubClientStatusView.rows(store: store, sources: [workBuddy]).isEmpty)
        store.settings.update { $0.setLiveStatus(for: "WorkBuddy", enabled: true) }
        let missing = SourceStatus(id: "workbuddy", name: "WorkBuddy", detail: "", state: .notDetected)
        XCTAssertTrue(HubClientStatusView.rows(store: store, sources: [missing]).isEmpty)
    }

    @MainActor
    func testQuotaClientsDoNotGainDuplicateEntries() throws {
        let (store, defaults, domain) = try makeStore()
        defer { defaults.removePersistentDomain(forName: domain) }
        let codex = AgentDescriptor(id: "codex", vendor: "Codex", model: "Weekly", source: "fixture", enabled: true)
        store.settings.updateAgents { _ in [codex] }
        let sources = [SourceStatus(id: "codex-cli", name: "Codex", detail: "", state: .installed), workBuddy, workBuddy]
        XCTAssertEqual(HubClientStatusView.rows(store: store, sources: sources).map(\.source.name), ["WorkBuddy"])
    }

    @MainActor
    private func makeStore() throws -> (UsageStore, UserDefaults, String) {
        let domain = "AgentHUDTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        let settings = SettingsStore(defaults: defaults, defaultAgents: [])
        let now = now
        return (UsageStore(provider: DemoUsageProvider(), settings: settings, clock: { now }), defaults, domain)
    }

    private func session(ended: Date) -> LiveSession {
        LiveSession(id: "workbuddy:test", agentId: "workbuddy-model:test", task: "Fixture", terminal: nil,
                    startedAt: ended.addingTimeInterval(-60), endedAt: ended, pctOfWindow: nil,
                    tokensIn: 0, tokensOut: 0, client: "WorkBuddy", observedAt: now)
    }
}
