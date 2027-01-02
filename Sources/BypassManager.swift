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
    @Published var statusTitle = L10n.t("正在准备", "Preparing")
    @Published var statusDetail = L10n.t("读取设备信息…", "Reading device info…")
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
        case .preparing: return L10n.t("正在准备…", "Preparing…")
        case .ready: return L10n.t("一键解除限制", "Remove 3-App Limit")
        case .running: return L10n.t("正在解除限制…", "Removing…")
        case .done: return L10n.t("再次解除限制", "Run Again")
        case .failed: return L10n.t("重试", "Retry")
        }
    }

    var canTapAction: Bool {
        profileReady && phase != .preparing && phase != .running
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    private var deviceModel: String {
        var systemInfo = utsname()
        uname(&systemInfo)
        return withUnsafeBytes(of: &systemInfo.machine) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
    }

    private var osVersion: String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
    }

    func bootstrap() {
        guard !hasBootstrapped else { return }
        hasBootstrapped = true
        installCallbacks()

        phase = .preparing
        statusTitle = L10n.t("正在准备", "Preparing")
        statusDetail = L10n.t("获取设备签名配置…", "Loading device profile…")
        progress = 0

        appendLog("(sys) Unlimit3 \(appVersion) · iOS \(osVersion) · \(deviceModel)")
        appendLog(L10n.t("(sys) 正在加载签名配置…", "(sys) loading signature profile…"))

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            _ = RemoteProfileUpdater.shared.ensureProfileForStartup()

            DispatchQueue.main.async {
                offsets_init()
                init_offsets()
                let ready = lara_profile_ready()
                self.profileReady = ready

                if ready {
                    self.appendLog(L10n.t("(sys) 签名配置就绪（Ed25519 验签通过）", "(sys) signature profile verified (Ed25519)"))
                    self.phase = .ready
                    self.statusTitle = L10n.t("准备就绪", "Ready")
                    self.statusDetail = L10n.t("点击下方按钮，解除免费 Apple ID 侧载 3 个 App 的限制。", "Tap the button below to remove the 3-app sideload limit for free Apple IDs.")

                    DispatchQueue.global(qos: .utility).async {
                        let scanned = Self.scanApps()
                        DispatchQueue.main.async {
                            if scanned.isEmpty {
                                self.appendLog(L10n.t("(scan) 应用列表受沙盒限制，解除限制后自动检测", "(scan) app list confined by sandbox; unlocks after removal"))
                            } else {
                                let done = scanned.filter { $0.bypassed }.count
                                self.apps = scanned
                                self.appendLog(L10n.t("(scan) 检测到 \(scanned.count) 个侧载应用 · \(done) 个已解除", "(scan) \(scanned.count) sideloaded app(s) · \(done) already removed"))
                            }
                            self.appendLog(L10n.t("(sys) 就绪，等待解除操作", "(sys) ready — waiting for action"))
                        }
                    }
                } else {
                    let machine = String(cString: lara_profile_current_machine())
                    let build = String(cString: lara_profile_current_build())
                    self.appendLog(L10n.t("(sys) 签名配置不可用：\(machine) / \(build)", "(sys) profile unavailable: \(machine) / \(build)"))
                    self.phase = .failed
                    self.statusTitle = L10n.t("当前设备暂不支持", "Device Not Supported")
                    self.statusDetail = L10n.t("\(machine) / \(build) 没有可用的签名配置。", "No signature profile for \(machine) / \(build).")
                }
            }
        }
    }

    /// 手动刷新侧载应用列表（解除限制后沙盒可读，才能列出 App）。
    func refreshApps() {
        guard !isBusy else { return }
        appendLog(L10n.t("(scan) 刷新应用列表…", "(scan) refreshing app list…"))
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let scanned = Self.scanApps()
            DispatchQueue.main.async {
                guard let self else { return }
                if scanned.isEmpty {
                    self.appendLog(L10n.t("(scan) 暂未发现侧载应用（沙盒受限，需先解除限制）", "(scan) no sideloaded apps found (sandbox limited; unlock first)"))
                } else {
                    let done = scanned.filter { $0.bypassed }.count
                    self.apps = scanned
                    self.appendLog(L10n.t("(scan) 检测到 \(scanned.count) 个侧载应用 · \(done) 个已解除", "(scan) \(scanned.count) sideloaded app(s) · \(done) already removed"))
                }
            }
        }
    }

    func oneTapBypass() {
        guard canTapAction else { return }

        phase = .running
        statusTitle = L10n.t("正在解除限制", "Removing Limit")
        statusDetail = L10n.t("初始化内核利用…", "Initializing kernel exploit…")
        progress = 0.10
        logText = ""
        appendLog(L10n.t("(bypass) 开始执行解除流程", "(bypass) starting removal"))

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }

            offsets_init()
            init_offsets()
            if !lara_profile_ready() {
                self.fail(L10n.t("签名配置不可用，请联网后重试。", "Signature profile unavailable. Go online and retry."))
                return
            }

            if !ds_is_ready() {
                let result = ds_run()
                if result != 0 || !ds_is_ready() {
                    self.fail(L10n.t("内核利用未就绪（\(result)），可重启手机后再试。", "Kernel exploit not ready (\(result)). Reboot and retry."))
                    return
                }
            }

            DispatchQueue.main.async {
                self.exploitReady = true
                self.progress = max(self.progress, 0.72)
                self.statusTitle = L10n.t("正在解除沙盒", "Escaping Sandbox")
                self.statusDetail = L10n.t("准备访问应用容器…", "Preparing app container access…")
            }

            let sbxResult = sbx_escape(ds_get_our_proc())
            if sbxResult != 0 {
                self.fail(L10n.t("沙盒读取权限未建立（\(sbxResult)），请重试或重启 App。", "Sandbox read access failed (\(sbxResult)). Retry or restart the app."))
                return
            }

            DispatchQueue.main.async {
                self.sandboxReady = true
                self.progress = max(self.progress, 0.82)
                self.statusTitle = L10n.t("正在解除限制", "Removing Limit")
                self.statusDetail = L10n.t("扫描并移除免费 ID 侧载限制标记…", "Scanning and removing sideload validation flags…")
            }

            self.reportPanics()

            let result = Self.performBypass()

            DispatchQueue.main.async {
                self.apps = result.apps
                self.progress = 1.0

                if let writeError = result.writeError {
                    self.phase = .failed
                    self.statusTitle = L10n.t("写入权限未建立", "Write Access Failed")
                    self.statusDetail = writeError
                } else if result.found == 0 {
                    self.phase = .done
                    self.statusTitle = L10n.t("未找到侧载应用", "No Sideloaded Apps")
                    self.statusDetail = L10n.t("没有发现带 embedded.mobileprovision 的侧载应用。", "No sideloaded apps with embedded.mobileprovision found.")
                } else if result.failed > 0 {
                    self.phase = .done
                    self.statusTitle = L10n.t("部分完成", "Partially Done")
                    self.statusDetail = L10n.t("已处理 \(result.processed) 个，失败 \(result.failed) 个。可再点一次重试。", "\(result.processed) processed, \(result.failed) failed. Tap again to retry.")
                } else if result.processed == 0 {
                    self.phase = .done
                    self.statusTitle = L10n.t("无需重复处理", "Already Clean")
                    self.statusDetail = L10n.t("当前 \(result.found) 个 App 均已解除免费 Apple ID 侧载 3 个 App 的限制。", "All \(result.found) app(s) already have the 3-app limit removed.")
                } else {
                    self.phase = .done
                    self.statusTitle = L10n.t("解除完成", "Limit Removed")
                    self.statusDetail = L10n.t("已解除 \(result.processed) 个 App 的免费 Apple ID 侧载 3 个 App 的限制。", "Removed the 3-app sideload limit from \(result.processed) app(s).")
                }
            }
        }
    }

    /// 主动重启设备：写内核只读代码页触发 panic，让系统强制重启并清空内核利用留下的状态。
    func rebootDevice() {
        guard ds_is_ready() else {
            appendLog(L10n.t("(reboot) 内核利用未就绪，跳过重启", "(reboot) kernel exploit not ready, skipping"))
            return
        }

        appendLog(L10n.t("(reboot) 正在触发内核重启，设备将在数秒内重启…", "(reboot) triggering kernel reboot; the device restarts in a few seconds…"))

        DispatchQueue.global(qos: .userInitiated).async {
            let kernbase = ds_get_kernel_base()
            ds_kwrite64(kernbase, 0xDEADBEEF)
        }
    }

    private func fail(_ message: String) {
        DispatchQueue.main.async {
            self.phase = .failed
            self.statusTitle = L10n.t("解除失败", "Failed")
            self.statusDetail = message
            self.progress = 1.0
            self.appendLog("(bypass) failed: " + message)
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

    private func reportPanics() {
        let panics = Self.scanPanics()
        if panics.isEmpty {
            appendLog(L10n.t("(panic) 最近 24 小时无内核崩溃记录", "(panic) no kernel panic records in the last 24 hours"))
            return
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm"
        let latest = panics[0]
        appendLog(L10n.t(
            "(panic) 最近 24 小时发现 \(panics.count) 份内核崩溃日志，最近 \(formatter.string(from: latest.date))：\(latest.name)",
            "(panic) \(panics.count) panic log(s) in the last 24 hours, latest \(formatter.string(from: latest.date)): \(latest.name)"
        ))

        if let reason = Self.panicReason(latest.path) {
            appendLog("(panic) " + reason)
            let lowered = reason.lowercased()
            if lowered.contains("sandbox") {
                appendLog(L10n.t(
                    "(panic) 崩溃涉及 sandbox，疑似沙盒扩展操作触发",
                    "(panic) sandbox-related panic, likely triggered by sandbox extension modification"
                ))
            } else if lowered.contains("sbflush") || lowered.contains("mbuf") || lowered.contains("socket") {
                appendLog(L10n.t(
                    "(panic) 崩溃涉及 socket 缓冲区，疑似内核利用通道触发",
                    "(panic) socket-buffer panic, likely triggered by the kernel exploit chain"
                ))
            }
        }
    }

    private static func scanPanics() -> [(name: String, date: Date, path: String)] {
        let fm = FileManager.default
        let roots = [
            "/var/mobile/Library/Logs/CrashReporter",
            "/System/Library/DiagnosticReports",
            "/var/db/DiagnosticReports"
        ]

        var seen = Set<String>()
        var results: [(name: String, date: Date, path: String)] = []

        for root in roots {
            guard let entries = try? fm.contentsOfDirectory(atPath: root) else { continue }

            for entry in entries where entry.hasPrefix("panic-full") && entry.hasSuffix(".ips") {
                if seen.contains(entry) { continue }
                seen.insert(entry)

                let path = root + "/" + entry
                let attrs = try? fm.attributesOfItem(atPath: path)
                let date = (attrs?[.modificationDate] as? Date) ?? Date.distantPast
                results.append((entry, date, path))
            }
        }

        // 只看最近 24 小时的记录：旧日志不参与统计，也不去读它们
        let cutoff = Date().addingTimeInterval(-24 * 60 * 60)
        return results
            .filter { $0.date >= cutoff }
            .sorted(by: { $0.date > $1.date })
    }

    private static func panicReason(_ path: String) -> String? {
        guard let handle = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? handle.close() }

        guard let data = try? handle.read(upToCount: 16384),
              let text = String(data: data, encoding: .utf8) else { return nil }

        // iOS 17+ 的 panic-full .ips 是 JSON，panic 原因在 "panicString" 值里
        guard let headRange = text.range(of: "panic(cpu") else { return nil }

        var head = String(text[headRange.lowerBound...])
        // JSON 文本里的换行是字面 \n（反斜杠 + n），按它截断 panic 头
        if let cut = head.range(of: "\\n") {
            head = String(head[..<cut.lowerBound])
        }
        if let cut = head.range(of: "\n") {
            head = String(head[..<cut.lowerBound])
        }

        var reason = String(head.prefix(200))

        // panic 头后通常跟着 "\n @文件:行号"，把它补上
        let window = String(text[headRange.lowerBound...].prefix(600))
        if let regex = try? NSRegularExpression(pattern: "@[A-Za-z0-9_]+\\.[a-z]+:[0-9]+"),
           let match = regex.firstMatch(in: window, range: NSRange(window.startIndex..., in: window)),
           let fileRange = Range(match.range, in: window) {
            let fileRef = String(window[fileRange])
            if !reason.contains(fileRef) {
                reason += " " + fileRef
            }
        }

        return reason
    }

    private static func performBypass() -> BypassResult {
        let before = scanApps()
        BypassManager.shared.appendLog(L10n.t("(scan) 检测到 \(before.count) 个侧载应用", "(scan) \(before.count) sideloaded app(s) detected"))

        var processed = 0
        var failed = 0
        var writeError: String? = nil

        let pending = before.filter { !$0.bypassed }
        if pending.isEmpty {
            BypassManager.shared.appendLog(L10n.t("(bypass) 全部应用均已解除，无需处理", "(bypass) all apps already clean"))
        } else {
            BypassManager.shared.appendLog(L10n.t("(bypass) \(pending.count) 个应用待处理", "(bypass) \(pending.count) app(s) pending"))

            if sbx_begin_write() != 0 {
                writeError = L10n.t("无法启用应用目录写入权限，请重试。", "Could not enable write access to app containers. Retry.")
                failed = pending.count
                BypassManager.shared.appendLog("(bypass) write root unavailable")
            } else {
                for app in pending {
                    _ = app.path.withCString { apfs_own($0, uid_t(501), gid_t(501)) }

                    // 清理会阻止 removexattr 的 APFS 阻塞标志（immutable/append 等）。
                    _ = app.path.withCString { apfs_clear_flags($0) }

                    errno = 0
                    var rc = removexattr(app.path, xattrKey, 0)
                    var code = rc == 0 ? 0 : errno

                    // 仍失败（EPERM）时，申请该 bundle 路径的 read-write token 再试一次。
                    if rc != 0 && code == EPERM {
                        if app.path.withCString({ sbx_grant_path_token($0) }) == 0 {
                            errno = 0
                            rc = removexattr(app.path, xattrKey, 0)
                            code = rc == 0 ? 0 : errno
                        }
                    }

                    if rc == 0 || code == ENOATTR {
                        processed += 1
                        BypassManager.shared.appendLog(L10n.t("(bypass) 已解除：\(app.name)", "(bypass) removed flag: \(app.name)"))
                    } else {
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
