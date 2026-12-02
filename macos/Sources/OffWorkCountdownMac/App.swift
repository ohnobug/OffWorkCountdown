import SwiftUI
import AppKit
import CoreGraphics

@MainActor final class ClockModel: ObservableObject {
    @Published var now = Date()
    @Published var start = 540
    @Published var end = 1080
    @Published var showTitle = false
    @Published var showProgress = false
    @Published var editing = true
    @Published var opacity = 0.9
    var onSave: (() -> Void)?, onSettings: (() -> Void)?, onOpacity: ((Double) -> Void)?
    var info: ShiftInfo { WorkClock.calculate(now: now, startMinute: start, endMinute: end) }
    var height: CGFloat { 118 + (showTitle ? 30 : 0) + (showProgress ? 36 : 0) + (editing ? 98 : 0) }
}
struct ClockCard: View {
    @ObservedObject var model: ClockModel
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack { if model.showTitle { Text("下班倒计时").font(.headline) }; Spacer(); Text(model.info.state.rawValue).font(.caption).foregroundStyle(Color.mint) }
            let text = WorkClock.text(model.info.remainingMilliseconds)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(String(text.prefix(8))).font(.system(size: 45, weight: .semibold, design: .rounded))
                Text(String(text.suffix(4))).font(.system(size: 19, weight: .medium, design: .monospaced)).foregroundStyle(.secondary)
            }.monospacedDigit()
            if model.showProgress {
                ProgressView(value: model.info.progress).tint(.mint)
                Text("工作进度 \(Int(model.info.progress * 100))%").font(.caption).foregroundStyle(.secondary)
            }
            if model.editing {
                Divider()
                HStack { Text("不透明度 \(Int(model.opacity * 100))%").font(.caption); Slider(value: $model.opacity, in: 0.4...1).onChange(of: model.opacity) { model.onOpacity?($0) } }
                HStack { Button("时间设置") { model.onSettings?() }; Spacer(); Button("保存并嵌入桌面") { model.onSave?() }.buttonStyle(.borderedProminent).tint(.mint) }
            }
        }.padding(20).frame(width: 340).background(Color(red: 0.07, green: 0.10, blue: 0.14)).foregroundStyle(.white).clipShape(RoundedRectangle(cornerRadius: 20)).environment(\.colorScheme, .dark)
    }
}
struct SettingsView: View {
    @State var start: Date
    @State var end: Date
    @State var title: Bool
    @State var progress: Bool
    @State private var error = ""
    var save: (Date, Date, Bool, Bool) -> Void
    var cancel: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("让下班，变得看得见。").font(.title2.bold())
            Text("设置每天的工作时段和卡片显示内容。").foregroundStyle(.secondary)
            DatePicker("上班时间", selection: $start, displayedComponents: .hourAndMinute)
            DatePicker("下班时间", selection: $end, displayedComponents: .hourAndMinute)
            Text("采用 24 小时制；下班早于上班时，按跨午夜班次计算。每天重复，包括周末。").font(.caption).foregroundStyle(.secondary)
            Divider()
            Toggle("显示标题（下班倒计时）", isOn: $title)
            Toggle("显示工作进度（百分比和进度条）", isOn: $progress)
            Text(error).foregroundStyle(.red).font(.caption)
            HStack {
                Spacer(); Button("取消", action: cancel)
                Button("保存设置") {
                    let calendar = Calendar.current
                    if calendar.component(.hour, from: start) == calendar.component(.hour, from: end) && calendar.component(.minute, from: start) == calendar.component(.minute, from: end) { error = "上下班时间不能相同。" }
                    else { save(start, end, title, progress) }
                }.keyboardShortcut(.defaultAction).buttonStyle(.bordered).foregroundStyle(Color.primary)
            }
        }.padding(28).frame(width: 430).background(Color(NSColor.windowBackgroundColor))
    }
}
@MainActor final class DesktopDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let defaults = UserDefaults.standard
    private let model = ClockModel()
    private var window: NSWindow!, settings: NSWindow?, statusItem: NSStatusItem?, timer: Timer?
    func applicationDidFinishLaunching(_ notification: Notification) {
        model.start = defaults.object(forKey: "start") as? Int ?? 540
        model.end = defaults.object(forKey: "end") as? Int ?? 1080
        if !(0..<1440).contains(model.start) || !(0..<1440).contains(model.end) || model.start == model.end { model.start = 540; model.end = 1080 }
        model.showTitle = defaults.bool(forKey: "showTitle"); model.showProgress = defaults.bool(forKey: "showProgress")
        model.opacity = min(1, max(0.4, defaults.object(forKey: "opacity") as? Double ?? 0.9))
        model.editing = !defaults.bool(forKey: "hasPosition")
        model.onSave = { [weak self] in self?.savePlacement() }
        model.onSettings = { [weak self] in self?.showSettings() }
        model.onOpacity = { [weak self] value in self?.window.alphaValue = value }
        window = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 340, height: model.height), styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: ClockCard(model: model))
        window.backgroundColor = .clear; window.isOpaque = false; window.hasShadow = false
        window.alphaValue = model.opacity; window.isReleasedWhenClosed = false; window.delegate = self
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        if defaults.bool(forKey: "hasPosition") { window.setFrameOrigin(NSPoint(x: defaults.double(forKey: "x"), y: defaults.double(forKey: "y"))) }
        clampPosition(); configureLevel()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem?.button?.image = NSImage(systemSymbolName: "clock", accessibilityDescription: "下班倒计时")
        let menu = NSMenu()
        for (title, action) in [("时间与显示设置", #selector(showSettings)), ("调整桌面位置", #selector(editPlacement)), ("退出", #selector(quit))] {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: ""); item.target = self; menu.addItem(item)
        }
        statusItem?.menu = menu
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in Task { @MainActor in self?.model.now = Date() } }
        if model.editing { showSettings() }
    }
    private func configureLevel() {
        window.setContentSize(NSSize(width: 340, height: model.height))
        window.isMovableByWindowBackground = model.editing
        window.ignoresMouseEvents = !model.editing
        window.level = model.editing ? .floating : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) - 1)
        window.orderFrontRegardless()
    }
    private func clampPosition() {
        let frame = window.frame
        let screen = NSScreen.screens.first(where: { $0.visibleFrame.intersects(frame) }) ?? NSScreen.main
        guard let bounds = screen?.visibleFrame else { return }
        window.setFrameOrigin(NSPoint(x: min(max(frame.minX, bounds.minX), max(bounds.minX, bounds.maxX - frame.width)), y: min(max(frame.minY, bounds.minY), max(bounds.minY, bounds.maxY - frame.height))))
    }
    private func savePlacement() {
        defaults.set(window.frame.minX, forKey: "x"); defaults.set(window.frame.minY, forKey: "y")
        defaults.set(true, forKey: "hasPosition"); defaults.set(model.opacity, forKey: "opacity")
        model.editing = false; configureLevel(); clampPosition()
    }
    @objc func editPlacement() { model.editing = true; configureLevel(); clampPosition(); NSApp.activate(ignoringOtherApps: true) }
    @objc func showSettings() {
        if let settings, settings.isVisible { settings.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true); return }
        let calendar = Calendar.current, midnight = calendar.startOfDay(for: Date())
        let view = SettingsView(start: calendar.date(byAdding: .minute, value: model.start, to: midnight)!, end: calendar.date(byAdding: .minute, value: model.end, to: midnight)!, title: model.showTitle, progress: model.showProgress,
            save: { [weak self] start, end, title, progress in
                guard let self else { return }
                self.model.start = calendar.component(.hour, from: start) * 60 + calendar.component(.minute, from: start)
                self.model.end = calendar.component(.hour, from: end) * 60 + calendar.component(.minute, from: end)
                self.model.showTitle = title; self.model.showProgress = progress
                self.defaults.set(self.model.start, forKey: "start"); self.defaults.set(self.model.end, forKey: "end")
                self.defaults.set(title, forKey: "showTitle"); self.defaults.set(progress, forKey: "showProgress")
                self.settings?.close(); self.configureLevel()
            }, cancel: { [weak self] in self?.settings?.close() })
        let panel = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 486, height: 430), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        panel.title = "下班倒计时 · 设置"; panel.contentView = NSHostingView(rootView: view)
        panel.isReleasedWhenClosed = false; panel.center(); settings = panel
        panel.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true)
    }
    @objc func quit() { NSApp.terminate(nil) }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
@MainActor func screenshot(_ path: String, settings: Bool) throws {
    _ = NSApplication.shared
    let view: NSView
    if settings {
        let date = Calendar.current.startOfDay(for: Date())
        view = NSHostingView(rootView: SettingsView(start: date.addingTimeInterval(9 * 3600), end: date.addingTimeInterval(18 * 3600), title: false, progress: false, save: { _, _, _, _ in }, cancel: {}))
        view.frame = NSRect(x: 0, y: 0, width: 486, height: 430)
    } else {
        let model = ClockModel(); model.showTitle = true; model.showProgress = true
        view = NSHostingView(rootView: ClockCard(model: model)); view.frame = NSRect(x: 0, y: 0, width: 340, height: model.height)
    }
    let window = NSWindow(contentRect: view.frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.contentView = view
    view.wantsLayer = true
    if settings { view.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor }
    window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true)
    RunLoop.current.run(until: Date().addingTimeInterval(0.2))
    view.layoutSubtreeIfNeeded(); view.displayIfNeeded()
    guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { throw NSError(domain: "Screenshot", code: 1) }
    view.cacheDisplay(in: view.bounds, to: bitmap)
    guard let data = bitmap.representation(using: .png, properties: [:]) else { throw NSError(domain: "Screenshot", code: 2) }
    try data.write(to: URL(fileURLWithPath: path)); window.orderOut(nil)
}
@main @MainActor struct OffWorkCountdownApplication {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        if let index = CommandLine.arguments.firstIndex(of: "--screenshot"), CommandLine.arguments.count > index + 1 {
            do { try screenshot(CommandLine.arguments[index + 1], settings: CommandLine.arguments.contains("--settings")); exit(0) }
            catch { fputs("Screenshot failed: \(error)\n", stderr); exit(1) }
        }
        let delegate = DesktopDelegate(); app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
