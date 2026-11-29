import AppKit
import SwiftUI
import XCTest
@testable import AgentHUDCore
@testable import AgentHUDDesktop

final class HubPanelTests: XCTestCase {
    @MainActor
    func testPinKeepsPanelOpenAndUnpinRestoresHoverCollapse() async throws {
        _ = NSApplication.shared
        let domain = "app.agenthud.tests.pin.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let settings = SettingsStore(defaults: defaults)
        settings.update { $0.hoverDelayMs = 0; $0.collapseDelayMs = 0 }
        let usage = UsageStore(provider: DemoUsageProvider(), settings: settings)
        let hud = ScreenHUD(key: "pin-test", screen: NSScreen.main, store: usage, settings: settings)
        defer { hud.close() }
        hud.toggleFromKeyboard()
        hud.pointer(inside: true)
        hud.togglePin()
        hud.pointer(inside: false)
        hud.dismissFromOutside(at: CGPoint(x: -100000, y: -100000))
        XCTAssertTrue(hud.isPinned && hud.isOpen)
        hud.pointer(inside: true)
        hud.togglePin()
        XCTAssertFalse(hud.isPinned || hud.keyboardHeld)
        XCTAssertTrue(hud.isOpen)
        hud.pointer(inside: false)
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertFalse(hud.isOpen)
        hud.toggleFromKeyboard()
        hud.togglePin()
        hud.forceCollapse()
        XCTAssertFalse(hud.isPinned || hud.isOpen)
    }

    @MainActor
    func testExpandedHubStaysDarkAcrossAppearanceChanges() async throws {
        _ = NSApplication.shared
        let domain = "app.agenthud.tests.appearance.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let settings = SettingsStore(defaults: defaults, defaultAgents: DemoData.agents)
        let store = UsageStore(provider: DemoUsageProvider(), settings: settings)
        store.replace(report: DemoUsageProvider.report(agents: settings.agents, historyHours: 24, now: Date()))
        let host = NSHostingView(rootView: AnyView(EmptyView()))
        let window = NSWindow(contentRect: CGRect(x: -20000, y: -20000, width: 540, height: 700),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }
        for scheme in [ColorScheme.light, .dark, .light] {
            var root = IslandRootView.placeholder
            root = IslandRootView(store: store, isOpen: true, collapsedSize: root.collapsedSize,
                                  collapsedTopRadius: root.collapsedTopRadius,
                                  collapsedBottomRadius: root.collapsedBottomRadius,
                                  lightBorder: false, onOpenStats: {})
            host.rootView = AnyView(root.environment(\.colorScheme, scheme))
            host.frame = CGRect(x: 0, y: 0, width: 540, height: 700)
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(80))
            let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            let color = try XCTUnwrap(bitmap.colorAt(x: 50, y: bitmap.pixelsHigh / 2)?.usingColorSpace(.deviceRGB))
            let output = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
                .appendingPathComponent("build/validation/hub-\(scheme == .light ? "light" : "dark").png")
            try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
            try XCTUnwrap(bitmap.representation(using: .png, properties: [:])).write(to: output)
            XCTAssertLessThan(color.redComponent, 0.1, "Hub stays black even when independent windows use light appearance")
        }
    }

    @MainActor
    func testKeyboardOpenStaysOpenAndCloseRequiresPointerExit() async throws {
        _ = NSApplication.shared
        let domain = "app.agenthud.tests.hub.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let settings = SettingsStore(defaults: defaults)
        settings.update { $0.hoverDelayMs = 0; $0.collapseDelayMs = 0 }
        let usage = UsageStore(provider: DemoUsageProvider(), settings: settings)
        let hud = ScreenHUD(key: "test", screen: NSScreen.main, store: usage, settings: settings)
        defer { hud.close() }
        hud.toggleFromKeyboard()
        XCTAssertTrue(hud.isOpen && hud.keyboardHeld)
        hud.pointer(inside: true)
        hud.pointer(inside: false)
        XCTAssertTrue(hud.isOpen, "Moving to the keyboard-opened panel must not collapse it")
        hud.pointer(inside: true)
        hud.toggleFromKeyboard()
        XCTAssertFalse(hud.isOpen)
        hud.pointer(inside: true)
        XCTAssertFalse(hud.isOpen, "A stationary pointer must not reopen a dismissed panel")
        hud.pointer(inside: false)
        hud.toggleFromKeyboard()
        hud.dismissFromOutside(at: CGPoint(x: -100000, y: -100000))
        XCTAssertFalse(hud.isOpen || hud.keyboardHeld)
    }
}
