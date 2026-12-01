import SwiftUI
import AgentHUDCore

/// Session-only clients remain discoverable even when their last session falls outside the compact summary.
struct HubClientStatusView: View {
    let store: UsageStore
    var focusVendor: String? = nil
    var sources: [SourceStatus]? = nil
    let onOpenSettings: () -> Void

    struct Row: Identifiable {
        let source: SourceStatus
        let running: Int
        let recent: Int
        var id: String { source.id }

        var status: String {
            if running > 0 { return L10n.text("\(running) 个运行中", "\(running) running") }
            if recent > 0 { return L10n.text("最近 24 小时 · \(recent) 个会话", "Last 24h · \(recent) sessions") }
            return L10n.text("暂无近期会话", "No recent sessions")
        }
    }

    var body: some View {
        let rows = Self.rows(store: store, sources: sources ?? store.detectedSources, focusVendor: focusVendor)
        if !rows.isEmpty {
            VStack(spacing: 8) {
                ForEach(rows) { row in
                    Button(action: onOpenSettings) {
                        HStack(spacing: 8) {
                            AgentLogo(vendor: row.source.name, size: 16)
                            Text(row.source.name).font(.ui(12, .semibold))
                            Spacer(minLength: 8)
                            Text(row.status).font(.ui(11)).foregroundStyle(Theme.island.secondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("hub-client-\(row.id)")
                    .help(L10n.text("读取本地会话。仅打开客户端不会生成会话；此客户端暂无可显示的额度。点击管理智能体。",
                                    "Reads local sessions. Opening the app alone creates no session; no quota is available here. Click to manage agents."))
                }
            }
            .padding(.top, 8)
            .topDivider(Theme.island.divider)
        }
    }

    static func rows(store: UsageStore, sources: [SourceStatus], focusVendor: String? = nil) -> [Row] {
        let view = store.view
        let represented = Set((view.rowGroups.map(\.vendor) + view.billing.map(\.vendor)).map(AgentArtwork.markKey))
        let focus = focusVendor.map(AgentArtwork.markKey)
        let cutoff = view.now.addingTimeInterval(-24 * 3600)
        var seen = Set<String>()
        return sources.compactMap { source in
            let mark = AgentArtwork.markKey(source.name)
            guard source.state != .notDetected, source.supportsLiveStatus,
                  store.settings.settings.liveStatusEnabled(for: source.name),
                  !represented.contains(mark), focus == nil || focus == mark,
                  seen.insert(mark).inserted else { return nil }
            let sessions = view.sessions.filter {
                !$0.session.accountWide && $0.source.agentVendor.map(AgentArtwork.markKey) == mark
            }
            return Row(source: source, running: sessions.filter(\.phase.isInFlight).count,
                       recent: sessions.filter { $0.phase.isInFlight || $0.lastEventAt >= cutoff }.count)
        }
    }
}
