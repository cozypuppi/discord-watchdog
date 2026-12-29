import SwiftUI
import AppKit
import CoreGraphics
import ServiceManagement

class WatchdogEngine: ObservableObject {
    static let shared = WatchdogEngine()
    @Published var enabled: Bool = true
    @Published var isIdle90Sec: Bool = false
    private var idleTimer: Timer?
    private var tickTimer: Timer?
    private var tickCount: Int = 90
    private var discordMissingTicks: Int = 0
    private var lastAutoMoveDate: Date = .distantPast
    private let resDir = "/Applications/Discord Watchdog.app/Contents/Resources"

    init() {
        setLoginItem(enabled: true)
        startTimers()
        scheduleTick()
    }

    func startTimers() {
        idleTimer?.invalidate()
        tickTimer?.invalidate()
        idleTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.updateIdleBadge()
        }
        tickTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            self?.scheduleTick()
        }
    }

    func setLoginItem(enabled: Bool) {
        if #available(macOS 13.0, *) {
            if enabled {
                try? SMAppService.mainApp.register()
            } else {
                try? SMAppService.mainApp.unregister()
            }
        }
    }

    func turnOn() {
        enabled = true
        setLoginItem(enabled: true)
        startTimers()
        scheduleTick()
    }

    func turnOffAndQuit() {
        enabled = false
        isIdle90Sec = false
        idleTimer?.invalidate()
        tickTimer?.invalidate()
        idleTimer = nil
        tickTimer = nil
        setLoginItem(enabled: false)
        _ = runCmd("/usr/bin/pkill", ["-9", "-f", "patch-vencord.sh"], async: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            NSApplication.shared.terminate(nil)
        }
    }

    func uninstallCompletely() {
        enabled = false
        isIdle90Sec = false
        idleTimer?.invalidate()
        tickTimer?.invalidate()
        setLoginItem(enabled: false)
        let cleanup = """
        sleep 0.5
        osascript -e 'tell application "System Events" to delete (every login item whose name is "Discord Watchdog")' 2>/dev/null || true
        /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "/Applications/Discord Watchdog.app" 2>/dev/null || true
        rm -rf "/Applications/Discord Watchdog.app" ~/Library/LaunchAgents/com.user.discordwatchdog*.plist ~/Library/LaunchAgents/com.user.keepdiscordalive.plist
        killall backgroundtaskmanagementd 2>/dev/null || true
        """
        _ = runCmd("/bin/zsh", ["-c", cleanup], async: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            NSApplication.shared.terminate(nil)
        }
    }

    func reset() {
        enabled = false
        isIdle90Sec = false
        idleTimer?.invalidate()
        tickTimer?.invalidate()
        _ = runCmd("/usr/bin/pkill", ["-9", "-f", "patch-vencord.sh"], async: true)
        _ = runCmd("/bin/zsh", ["-c", "sleep 0.6 && open -a \"/Applications/Discord Watchdog.app\""], async: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            NSApplication.shared.terminate(nil)
        }
    }

    private func runCmd(_ path: String, _ args: [String], async: Bool = false) -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        p.environment = env
        if async {
            p.standardOutput = FileHandle.nullDevice
            p.standardError = FileHandle.nullDevice
            try? p.run()
            return ""
        }
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        try? p.run()
        p.waitUntilExit()
        return String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    }

    private func passiveIdleSeconds() -> Double {
        if Date().timeIntervalSince(lastAutoMoveDate) < 1.5 {
            return 95.0
        }
        let anyEvent = CGEventType(rawValue: ~0)!
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyEvent)
    }

    func updateIdleBadge() {
        let idleNow = enabled && passiveIdleSeconds() >= 90.0
        if isIdle90Sec != idleNow {
            isIdle90Sec = idleNow
        }
    }

    func scheduleTick() {
        let active = enabled
        let idleNow = active && passiveIdleSeconds() >= 90.0

        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self = self, active else { return }

            let blockers = self.runCmd("/usr/bin/pgrep", ["-x", "osinstallersetupplaind|Installer Progress|reboot|shutdown"])
            if !blockers.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return }

            if self.tickCount >= 90 {
                _ = self.runCmd("/bin/zsh", [self.resDir + "/patch-vencord.sh"], async: true)
                self.tickCount = 0
            }

            let discordPid = self.runCmd("/usr/bin/pgrep", ["-x", "Discord"]).trimmingCharacters(in: .whitespacesAndNewlines)
            if discordPid.isEmpty {
                self.discordMissingTicks += 1
                if self.discordMissingTicks >= 3 {
                    _ = self.runCmd("/bin/zsh", [self.resDir + "/patch-vencord.sh"])
                    _ = self.runCmd("/usr/bin/open", ["-g", "-a", "Discord"], async: true)
                    self.discordMissingTicks = 0
                }
            } else {
                self.discordMissingTicks = 0
            }

            let udp = self.runCmd("/usr/sbin/lsof", ["-a", "-c", "Discord", "-i", "UDP"]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !udp.isEmpty {
                _ = self.runCmd("/usr/bin/caffeinate", ["-dimsu", "-t", "15"], async: true)
                if idleNow {
                    DispatchQueue.main.async { self.lastAutoMoveDate = Date() }
                    if let loc = CGEvent(source: nil)?.location,
                       let move = CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: loc, mouseButton: .left) {
                        move.post(tap: .cghidEventTap)
                    }
                }
            }
            self.tickCount += 1
        }
    }
}

class AppReopenDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        WatchdogEngine.shared.turnOn()
        return true
    }
}

@main
struct DiscordWatchdogApp: App {
    @NSApplicationDelegateAdaptor(AppReopenDelegate.self) var appDelegate
    @ObservedObject private var engine = WatchdogEngine.shared

    func makeMenuBarIcon(enabled: Bool, showAmberDot: Bool) -> NSImage {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 36, pixelsHigh: 36,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
        rep.size = NSSize(width: 18, height: 18)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

        let pngPath = "/Applications/Discord Watchdog.app/Contents/Resources/.MenuBarIcon.png"
        if let data = try? Data(contentsOf: URL(fileURLWithPath: pngPath)),
           let base = NSImage(data: data) {
            base.draw(in: NSRect(x: 0, y: 0, width: 18, height: 18), from: .zero, operation: .sourceOver, fraction: enabled ? 1.0 : 0.45)
        }

        if showAmberDot {
            let dot = NSRect(x: 10.6, y: 0.8, width: 6.6, height: 6.6)
            NSColor(calibratedRed: 0.94, green: 0.69, blue: 0.20, alpha: 1.0).setFill()
            NSBezierPath(ovalIn: dot).fill()
        }

        NSGraphicsContext.restoreGraphicsState()

        let img = NSImage(size: NSSize(width: 18, height: 18))
        img.addRepresentation(rep)
        img.isTemplate = false
        return img
    }

    var body: some Scene {
        MenuBarExtra {
            Text("Discord Watchdog • Active")
            Divider()
            Button("Turn Watchdog OFF") {
                engine.turnOffAndQuit()
            }
            Button("Reset Watchdog") {
                engine.reset()
            }
            Divider()
            Button("Uninstall Watchdog") {
                engine.uninstallCompletely()
            }
        } label: {
            Image(nsImage: makeMenuBarIcon(enabled: engine.enabled, showAmberDot: engine.isIdle90Sec))
                .id("\(engine.enabled)-\(engine.isIdle90Sec)")
        }
    }
}
