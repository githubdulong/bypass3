import Foundation
import SwiftUI
import UIKit
import Darwin

struct BypassApp: Identifiable {
    let id: String
    let name: String
    let bundleID: String
    let path: String
    let bypassed: Bool
    let icon: UIImage?
}

struct BypassResult {
    let apps: [BypassApp]
    let processed: Int
    let failed: Int
    let found: Int
    let writeError: String?
}

enum BypassPhase {
    case preparing
    case ready
    case running
    case done
    case failed
}

final class BypassManager: ObservableObject {
    static let shared = BypassManager()

    @Published var phase: BypassPhase = .preparing
    @Published var statusTitle = "正在准备"
    @Published var statusDetail = "读取设备信息…"
    @Published var progress: Double = 0
    @Published var apps: [BypassApp] = []
    @Published var logText = ""
    @Published var profileReady = false
    @Published var exploitReady = false
    @Published var sandboxReady = false

    private var hasBootstrapped = false
    private var callbacksInstalled = false

    private init() {}

    var isBusy: Bool {
        phase == .preparing || phase == .running
    }

    var actionTitle: String {
        switch phase {
        case .preparing: return "正在准备…"
        case .ready: return "一键解除限制"
        case .running: return "正在解除限制…"
        case .done: return "再次解除限制"
        case .failed: return "重试"
        }
    }

    var canTapAction: Bool {
        profileReady && phase != .preparing && phase != .running
    }

    func bootstrap() {
        guard !hasBootstrapped else { return }
        hasBootstrapped = true
        installCallbacks()

        phase = .preparing
        statusTitle = "正在准备"
        statusDetail = "获取设备签名配置…"
        progress = 0

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            _ = RemoteProfileUpdater.shared.ensureProfileForStartup()

            DispatchQueue.main.async {
                offsets_init()
                init_offsets()
                let ready = lara_profile_ready()
                self.profileReady = ready

                if ready {
                    self.phase = .ready
                    self.statusTitle = "准备就绪"
                    self.statusDetail = "点击下方按钮，解除免费 ID 侧载 3 个应用限制。"
                    self.progress = 0.05
                } else {
                    let machine = String(cString: lara_profile_current_machine())
                    let build = String(cString: lara_profile_current_build())
                    self.phase = .failed
                    self.statusTitle = "当前设备暂不支持"
                    self.statusDetail = "\(machine) / \(build) 没有可用的签名配置。"
                }
            }
        }
    }

    func oneTapBypass() {
        guard canTapAction else { return }

        phase = .running
        statusTitle = "正在解除限制"
        statusDetail = "初始化内核利用…"
        progress = 0.10
        logText = ""

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }

            offsets_init()
            init_offsets()
            if !lara_profile_ready() {
                self.fail("签名配置不可用，请联网后重试。")
                return
            }

            if !ds_is_ready() {
                let result = ds_run()
                if result != 0 || !ds_is_ready() {
                    self.fail("内核利用未就绪（\(result)），可重启手机后再试。")
                    return
                }
            }

            DispatchQueue.main.async {
                self.exploitReady = true
                self.progress = max(self.progress, 0.72)
                self.statusTitle = "正在解除沙盒"
                self.statusDetail = "准备访问应用容器…"
            }

            let sbxResult = sbx_escape(ds_get_our_proc())
            if sbxResult != 0 {
                self.fail("沙盒读取权限未建立（\(sbxResult)），请重试或重启 App。")
                return
            }

            DispatchQueue.main.async {
                self.sandboxReady = true
                self.progress = max(self.progress, 0.82)
                self.statusTitle = "正在解除限制"
                self.statusDetail = "扫描并移除免费 ID 侧载限制标记…"
            }

            let result = Self.performBypass()

            DispatchQueue.main.async {
                self.apps = result.apps
                self.progress = 1.0

                if let writeError = result.writeError {
                    self.phase = .failed
                    self.statusTitle = "写入权限未建立"
                    self.statusDetail = writeError
                } else if result.found == 0 {
                    self.phase = .done
                    self.statusTitle = "未找到侧载应用"
                    self.statusDetail = "没有发现带 embedded.mobileprovision 的侧载应用。"
                } else if result.failed > 0 {
                    self.phase = .done
                    self.statusTitle = "部分完成"
                    self.statusDetail = "已处理 \(result.processed) 个，失败 \(result.failed) 个。可再点一次重试。"
                } else if result.processed == 0 {
                    self.phase = .done
                    self.statusTitle = "无需重复处理"
                    self.statusDetail = "当前 \(result.found) 个应用均已解除免费 ID 侧载 3 个应用限制。"
                } else {
                    self.phase = .done
                    self.statusTitle = "解除完成"
                    self.statusDetail = "已解除 \(result.processed) 个应用的免费 ID 侧载 3 个应用限制。"
                }
            }
        }
    }

    private func fail(_ message: String) {
        DispatchQueue.main.async {
            self.phase = .failed
            self.statusTitle = "解除失败"
            self.statusDetail = message
            self.progress = 1.0
        }
    }

    private func installCallbacks() {
        guard !callbacksInstalled else { return }
        callbacksInstalled = true

        ds_set_log_callback { message in
            guard let message else { return }
            BypassManager.shared.appendLog("(ds) " + String(cString: message))
        }

        ds_set_status_callback { message in
            guard let message else { return }
            BypassManager.shared.appendLog("(ds) " + String(cString: message))
        }

        ds_set_progress_callback { value in
            DispatchQueue.main.async {
                let manager = BypassManager.shared
                guard manager.phase == .running else { return }
                manager.progress = max(manager.progress, 0.10 + value * 0.55)
            }
        }

        sbx_setlogcallback { message in
            guard let message else { return }
            BypassManager.shared.appendLog("(sbx) " + String(cString: message))
        }
    }

    func appendLog(_ line: String) {
        print(line)
        fflush(stdout)
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.logText.append(line)
            self.logText.append("\n")
            if self.logText.count > 30000 {
                self.logText = String(self.logText.suffix(20000))
            }
        }
    }

    private static let xattrKey = "com.apple.installd.validatedByFreeProfile"

    private static func isBypassed(_ bundlePath: String) -> Bool {
        errno = 0
        let size = getxattr(bundlePath, xattrKey, nil, 0, 0, 0)
        if size < 0 {
            return errno == ENOATTR
        }
        return false
    }

    private static func loadIcon(_ bundlePath: String) -> UIImage? {
        guard let bundle = Bundle(path: bundlePath) else { return nil }

        if let icons = bundle.infoDictionary?["CFBundleIcons"] as? [String: Any],
           let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
           let files = primary["CFBundleIconFiles"] as? [String] {
            for name in files.reversed() {
                if let image = UIImage(named: name, in: bundle, compatibleWith: nil) {
                    return image
                }
            }
        }

        if let name = bundle.infoDictionary?["CFBundleIconFile"] as? String,
           let image = UIImage(named: name, in: bundle, compatibleWith: nil) {
            return image
        }

        return nil
    }

    private static func scanApps() -> [BypassApp] {
        let fm = FileManager.default
        let roots = [
            "/private/var/containers/Bundle/Application",
            "/var/containers/Bundle/Application"
        ]

        var seen = Set<String>()
        var results: [BypassApp] = []

        for root in roots {
            guard let entries = try? fm.contentsOfDirectory(atPath: root) else { continue }

            for uuid in entries {
                let dir = root + "/" + uuid
                var isDir: ObjCBool = false
                guard fm.fileExists(atPath: dir, isDirectory: &isDir), isDir.boolValue else { continue }
                guard let apps = try? fm.contentsOfDirectory(atPath: dir) else { continue }

                for app in apps where app.hasSuffix(".app") {
                    let bundlePath = dir + "/" + app
                    let normalized = bundlePath.hasPrefix("/private/")
                        ? String(bundlePath.dropFirst(8))
                        : bundlePath

                    if seen.contains(normalized) { continue }

                    let mobileProvision = bundlePath + "/embedded.mobileprovision"
                    guard access(mobileProvision, F_OK) == 0 else { continue }
                    seen.insert(normalized)

                    let info = NSDictionary(contentsOfFile: bundlePath + "/Info.plist") as? [String: Any]
                    let name = (info?["CFBundleDisplayName"] as? String)
                        ?? (info?["CFBundleName"] as? String)
                        ?? app
                    let bundleID = (info?["CFBundleIdentifier"] as? String) ?? "unknown"

                    results.append(
                        BypassApp(
                            id: normalized,
                            name: name,
                            bundleID: bundleID,
                            path: bundlePath,
                            bypassed: isBypassed(bundlePath),
                            icon: loadIcon(bundlePath)
                        )
                    )
                }
            }
        }

        return results.sorted { $0.name.lowercased() < $1.name.lowercased() }
    }

    private static func performBypass() -> BypassResult {
        let before = scanApps()
        var processed = 0
        var failed = 0
        var writeError: String? = nil

        let pending = before.filter { !$0.bypassed }
        if !pending.isEmpty {
            if sbx_begin_write() != 0 {
                writeError = "无法启用应用目录写入权限，请重试。"
                failed = pending.count
                BypassManager.shared.appendLog("(bypass) write root unavailable")
            } else {
                for app in pending {
                    _ = app.path.withCString { apfs_own($0, uid_t(501), gid_t(501)) }

                    errno = 0
                    let rc = removexattr(app.path, xattrKey, 0)
                    if rc == 0 || errno == ENOATTR {
                        processed += 1
                    } else {
                        let code = errno
                        let reason = String(cString: strerror(code))
                        BypassManager.shared.appendLog("(bypass) removexattr failed \(app.path) errno=\(code) \(reason)")
                        failed += 1
                    }
                }
                if sbx_end_write() != 0 {
                    BypassManager.shared.appendLog("(bypass) write root restore failed")
                }
            }
        }

        let after = scanApps()
        return BypassResult(apps: after, processed: processed, failed: failed, found: before.count, writeError: writeError)
    }
}
