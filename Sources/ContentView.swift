import SwiftUI
import UIKit

struct ContentView: View {
    @ObservedObject private var mgr = BypassManager.shared
    @Environment(\.colorScheme) private var colorScheme
    @State private var showRebootConfirm = false

    private var blue: Color { Color(uiColor: .systemBlue) }
    private var indigo: Color { Color(uiColor: .systemIndigo) }
    private var green: Color { Color(uiColor: .systemGreen) }
    private var orange: Color { Color(uiColor: .systemOrange) }
    private var red: Color { Color(uiColor: .systemRed) }

    private var cardBackground: Color { Color(uiColor: .secondarySystemGroupedBackground) }

    private var statusTint: Color {
        switch mgr.phase {
        case .preparing, .ready: return blue
        case .running: return indigo
        case .done: return green
        case .failed: return red
        }
    }

    private var statusIcon: String {
        switch mgr.phase {
        case .preparing: return "gearshape.2.fill"
        case .ready: return "lock.fill"
        case .running: return "bolt.fill"
        case .done: return "checkmark.seal.fill"
        case .failed: return "exclamationmark.triangle.fill"
        }
    }

    private var bypassedCount: Int {
        mgr.apps.filter { $0.bypassed }.count
    }

    private var pendingCount: Int {
        max(mgr.apps.count - bypassedCount, 0)
    }

    private var logLines: [String] {
        mgr.logText
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map(String.init)
    }

    // 终端配色：黑、灰、绿、红
    private var termBg: Color {
        colorScheme == .dark
            ? Color(red: 0.055, green: 0.055, blue: 0.060)
            : Color(red: 0.995, green: 0.995, blue: 1.0)
    }

    private var termText: Color {
        colorScheme == .dark ? Color(white: 0.93) : Color(white: 0.09)
    }

    private var termDim: Color {
        colorScheme == .dark ? Color(white: 0.46) : Color(white: 0.53)
    }

    private var termGreen: Color {
        colorScheme == .dark
            ? Color(red: 0.32, green: 0.98, blue: 0.52)
            : Color(red: 0.05, green: 0.70, blue: 0.33)
    }

    // 危险操作（一键解除限制）用淡红色，区别于普通操作
    private var actionRed: Color {
        colorScheme == .dark
            ? Color(red: 1.0, green: 0.52, blue: 0.46)
            : Color(red: 0.82, green: 0.25, blue: 0.20)
    }

    private var termRed: Color {
        colorScheme == .dark
            ? Color(red: 1.0, green: 0.42, blue: 0.37)
            : Color(red: 0.82, green: 0.19, blue: 0.15)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(uiColor: .systemGroupedBackground).ignoresSafeArea()

                GeometryReader { geo in
                    ScrollView {
                        VStack(spacing: 16) {
                            header

                            statusCard
                            actionButton

                            if !mgr.apps.isEmpty {
                                appSection
                            } else if mgr.phase != .done {
                                emptyAppsHint
                            }

                            consoleCard

                            if mgr.phase == .done {
                                rebootHint
                            }

                            footer
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 2)
                        .padding(.bottom, 20)
                        .frame(minHeight: geo.size.height, alignment: .top)
                    }
                    .modifier(ScrollEdgeFade())
                }
            }
            .navigationTitle("Unlimit3")
            .navigationBarTitleDisplayMode(.large)
        }
        .onAppear { mgr.bootstrap() }
        .alert(L10n.t("重启设备？", "Restart Device?"), isPresented: $showRebootConfirm) {
            Button(L10n.t("取消", "Cancel"), role: .cancel) {}
            Button(L10n.t("重启", "Restart"), role: .destructive) { mgr.rebootDevice() }
        } message: {
            Text(L10n.t("会触发一次内核重启：屏幕可能短暂黑屏或卡一下，设备随后自动重启，约需 1 分钟。",
                        "This triggers a kernel reboot: the screen may go black or freeze briefly, then the device restarts automatically (about a minute)."))
        }
    }

    /// iOS 26 系统滚动边缘渐隐；旧系统沿用默认导航栏模糊
    private struct ScrollEdgeFade: ViewModifier {
        func body(content: Content) -> some View {
            if #available(iOS 26.0, *) {
                content.scrollEdgeEffectStyle(.soft, for: .top)
            } else {
                content
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(colorScheme == .dark ? "BrandMarkDark" : "BrandMarkLight")
                .resizable()
                .scaledToFill()
                .frame(width: 54, height: 54)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.t("解除免费 Apple ID 侧载 3 个 App 的限制", "Remove the 3-app sideload limit for free Apple IDs"))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
            }

            Spacer(minLength: 4)

            statusPill
        }
        .padding(.top, 2)
        .padding(.bottom, 10)
    }

    private var statusPill: some View {
        HStack(spacing: 5) {
            BlinkingDot(tint: statusTint)

            Text(statusPillText)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(statusTint)
                .lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(statusTint.opacity(0.12), in: Capsule())
        .padding(.trailing, 2)
    }

    private var statusPillText: String {
        switch mgr.phase {
        case .preparing: return L10n.t("准备中", "Preparing")
        case .ready: return L10n.t("已就绪", "Ready")
        case .running: return L10n.t("运行中", "Running")
        case .done: return L10n.t("已完成", "Done")
        case .failed: return L10n.t("需重试", "Retry")
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    if mgr.phase == .ready || mgr.phase == .running || mgr.phase == .done {
                        PulseHalo(tint: statusTint, diameter: 44, spread: 1.75, duration: mgr.phase == .running ? 1.4 : 2.1)
                    }
                    Circle()
                        .fill(statusTint.opacity(0.13))

                    Image(systemName: statusIcon)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(statusTint)
                        .modifier(BreathingScale(low: 1.0, high: 1.14, duration: 1.5, active: mgr.phase == .ready || mgr.phase == .running))
                }
                .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 3) {
                    Text(mgr.statusTitle)
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)

                    Text(mgr.statusDetail)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if mgr.phase == .running || mgr.phase == .preparing {
                ProgressView(value: min(max(mgr.progress, 0), 1))
                    .progressViewStyle(.linear)
                    .tint(statusTint)
            }

            if !mgr.apps.isEmpty {
                HStack(spacing: 9) {
                    statTile(
                        icon: "shippingbox.fill",
                        value: "\(mgr.apps.count)",
                        label: L10n.t("侧载应用", "Apps"),
                        tint: blue
                    )
                    statTile(
                        icon: "checkmark.seal.fill",
                        value: "\(bypassedCount)",
                        label: L10n.t("已解除", "Removed"),
                        tint: green
                    )
                    if pendingCount > 0 {
                        statTile(
                            icon: "clock.fill",
                            value: "\(pendingCount)",
                            label: L10n.t("待处理", "Pending"),
                            tint: orange
                        )
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func statTile(icon: String, value: String, label: String, tint: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tint)

            VStack(alignment: .leading, spacing: 1) {
                Text(value)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                Text(label)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var actionButton: some View {
        Button {
            mgr.oneTapBypass()
        } label: {
            HStack(spacing: 8) {
                if mgr.phase == .running {
                    ProgressView()
                        .controlSize(.small)
                        .tint(actionRed)
                } else {
                    Image(systemName: mgr.phase == .done ? "arrow.triangle.2.circlepath" : "lock.open.fill")
                        .font(.system(size: 15, weight: .semibold))
                }

                Text(mgr.actionTitle)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(actionRed)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(
                actionRed.opacity(colorScheme == .dark ? 0.22 : 0.12),
                in: RoundedRectangle(cornerRadius: 15, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .disabled(!mgr.canTapAction)
        .opacity(mgr.canTapAction ? 1 : 0.45)
    }

    private var appSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label(L10n.t("侧载应用", "Sideloaded Apps"), systemImage: "square.stack.3d.up.fill")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary)

                Spacer()

                Text(L10n.t("已解除 \(bypassedCount)/\(mgr.apps.count)", "\(bypassedCount)/\(mgr.apps.count) removed"))
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(green)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(green.opacity(0.12), in: Capsule())
            }
            .padding(.horizontal, 2)

            VStack(spacing: 0) {
                ForEach(Array(mgr.apps.enumerated()), id: \.element.id) { index, app in
                    appRow(app)

                    if index < mgr.apps.count - 1 {
                        Divider()
                            .overlay(Color.primary.opacity(0.08))
                            .padding(.leading, 68)
                    }
                }
            }
            .background(cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private func appRow(_ app: BypassApp) -> some View {
        HStack(spacing: 12) {
            if let icon = app.icon {
                Image(uiImage: icon)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 42, height: 42)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                Image(systemName: "app.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 42, height: 42)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(app.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(app.bundleID)
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if app.bypassed {
                ZStack {
                    Circle()
                        .fill(green.opacity(0.12))
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(green)
                }
                .frame(width: 28, height: 28)
            } else {
                Text(L10n.t("待处理", "Pending"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(orange)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(orange.opacity(0.12), in: Capsule())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private var consoleCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 5) {
                Text("$")
                    .foregroundStyle(termGreen)
                Text("unlimit3")
                    .foregroundStyle(termText)
                Text("--console")
                    .foregroundStyle(termDim)

                Spacer(minLength: 6)

                Text(L10n.t("\(logLines.count) 行", "\(logLines.count) lines"))
                    .font(.system(size: 10.5, weight: .regular, design: .monospaced))
                    .foregroundStyle(termDim)

                Button {
                    UIPasteboard.general.string = mgr.logText
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(termDim)
                        .frame(width: 26, height: 26)
                        .background(
                            Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.05),
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
            }
            .font(.system(size: 12, weight: .semibold, design: .monospaced))
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Rectangle()
                .fill(Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.07))
                .frame(height: 1)

            SelectableLogView(attributed: attributedLog, cursorColor: logPalette.green)
                .frame(height: 240)
        }
        .background(termBg, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08), lineWidth: 1)
        )
    }

    // MARK: - 日志分色

    private enum LogKind {
        case error, warning, success, meta, normal
    }

    private var logPalette: LogPalette {
        colorScheme == .dark
            ? LogPalette(
                text: UIColor(white: 0.92, alpha: 1),
                secondary: UIColor(white: 0.68, alpha: 1),
                dim: UIColor(white: 0.45, alpha: 1),
                green: UIColor(red: 0.32, green: 0.98, blue: 0.52, alpha: 1),
                amber: UIColor(red: 0.98, green: 0.76, blue: 0.28, alpha: 1),
                red: UIColor(red: 1.0, green: 0.42, blue: 0.37, alpha: 1)
            )
            : LogPalette(
                text: UIColor(white: 0.10, alpha: 1),
                secondary: UIColor(white: 0.34, alpha: 1),
                dim: UIColor(white: 0.55, alpha: 1),
                green: UIColor(red: 0.05, green: 0.70, blue: 0.33, alpha: 1),
                amber: UIColor(red: 0.74, green: 0.47, blue: 0.02, alpha: 1),
                red: UIColor(red: 0.80, green: 0.17, blue: 0.14, alpha: 1)
            )
    }

    private var attributedLog: NSAttributedString {
        let font = UIFont.monospacedSystemFont(ofSize: 11.5, weight: .regular)
        let tagFont = UIFont.monospacedSystemFont(ofSize: 11.5, weight: .medium)
        let para = NSMutableParagraphStyle()
        para.lineSpacing = 2.5
        para.paragraphSpacing = 4
        para.lineBreakMode = .byWordWrapping

        let out = NSMutableAttributedString()
        for (index, line) in logLines.enumerated() {
            let tag = logTag(line)
            let body = logBody(line)
            let color: UIColor
            switch logKind(for: line) {
            case .error: color = logPalette.red
            case .warning: color = logPalette.amber
            case .success: color = logPalette.green
            case .meta: color = logPalette.secondary
            case .normal: color = logPalette.text
            }
            if !tag.isEmpty {
                let padded = tag.count >= 8 ? tag + " " : tag.padding(toLength: 8, withPad: " ", startingAt: 0)
                out.append(NSAttributedString(string: padded, attributes: [
                    .font: tagFont,
                    .foregroundColor: logPalette.dim,
                    .paragraphStyle: para
                ]))
            }
            out.append(NSAttributedString(string: body, attributes: [
                .font: font,
                .foregroundColor: color,
                .paragraphStyle: para
            ]))
            if index < logLines.count - 1 {
                out.append(NSAttributedString(string: "\n", attributes: [
                    .font: font,
                    .paragraphStyle: para
                ]))
            }
        }
        if out.length > 0 {
            out.append(NSAttributedString(string: " ", attributes: [
                .font: font,
                .paragraphStyle: para
            ]))
        }
        out.append(NSAttributedString(string: "▊", attributes: [
            .font: font,
            .foregroundColor: logPalette.green,
            .paragraphStyle: para
        ]))
        return out
    }

    /// 取日志行前缀标签，如 "(sbx) ..." → "sbx"；无标签返回空串。
    private func logTag(_ line: String) -> String {
        guard line.hasPrefix("("), let close = line.firstIndex(of: ")") else { return "" }
        let tag = String(line[line.index(after: line.startIndex)..<close])
        return tag.count <= 8 ? tag : ""
    }

    /// 取去掉标签后的正文。
    private func logBody(_ line: String) -> String {
        guard !logTag(line).isEmpty, let close = line.firstIndex(of: ")") else { return line }
        let body = line[line.index(after: close)...]
        return body.hasPrefix(" ") ? String(body.dropFirst()) : String(body)
    }

    private func logKind(for line: String) -> LogKind {
        let lower = line.lowercased()
        if lower.contains("failed") || lower.contains("error") || lower.contains("refusing")
            || lower.contains("unavailable") || lower.contains("失败") || lower.contains("不可用")
            || lower.contains("无法") || lower.contains("panic(cpu") {
            return .error
        }
        if lower.contains("panic") {
            if lower.contains("无内核崩溃") || lower.contains("no kernel panic") { return .success }
            return .warning
        }
        if lower.contains("escaped") || lower.contains("ready") || lower.contains("success")
            || lower.contains("done") || lower.contains("就绪") || lower.contains("已解除")
            || lower.contains("验签通过") || lower.contains("removed") {
            return .success
        }
        if line.hasPrefix("(sys)") || line.hasPrefix("(scan)") {
            return .meta
        }
        return .normal
    }

    private var emptyAppsHint: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "square.stack.3d.up.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(blue)

                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t("没有检测到受限应用", "No restricted apps detected"))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)

                    Text(L10n.t("安装侧载应用后，再点上方「一键解除限制」。解除完成后，这里会列出被解除限制的应用。",
                                "Install a sideloaded app, then tap “One-Tap Unlock” above. Apps after unlocking will be listed here."))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                Button {
                    mgr.refreshApps()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(blue)
                        .frame(width: 28, height: 28)
                        .background(blue.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.t("刷新应用列表", "Refresh app list"))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(blue.opacity(0.18), lineWidth: 1)
        )
    }

    private var rebootHint: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "arrow.clockwise.circle.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(orange)

                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t("建议立刻重启一次设备", "Restart your device now"))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)

                    Text(L10n.t("内核利用会在内核里留下未清理的残留，继续跑着可能随时崩溃重启；主动重启一次把残留清干净，之后系统就恢复正常。",
                                "The kernel exploit leaves residual state inside the kernel; the system may panic and restart at any time. A deliberate restart clears it, and the system is back to normal afterwards."))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }

            Button {
                showRebootConfirm = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "power")
                        .font(.system(size: 13, weight: .bold))
                    Text(L10n.t("立即重启设备", "Restart Device"))
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(orange, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!mgr.exploitReady)
            .opacity(mgr.exploitReady ? 1 : 0.5)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(orange.opacity(0.22), lineWidth: 1)
        )
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    private var footer: some View {
        VStack(spacing: 10) {
            VStack(spacing: 5) {
                Text("Unlimit3 · v\(appVersion)")
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.primary.opacity(colorScheme == .dark ? 0.9 : 0.82))

                Text(L10n.t("内核利用基于 Terminus（GPL-3.0）",
                            "Kernel exploit based on Terminus (GPL-3.0)"))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            VStack(spacing: 1) {
                ForEach(creditRows, id: \.0) { row in
                    creditRow(title: row.0, name: row.1, url: row.2)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.primary.opacity(colorScheme == .dark ? 0.07 : 0.045))
            )

            Link(destination: URL(string: "https://github.com/githubdulong/bypass3")!) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left.forwardslash.chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                    Text("GitHub")
                        .font(.system(size: 10, weight: .semibold))
                    Image(systemName: "arrow.up.right.square")
                        .font(.system(size: 9, weight: .semibold))
                }
                .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
    }

    private var creditRows: [(String, String, String)] {
        [
            (
                L10n.t("漏洞与协议", "Vulnerability & protocol"),
                "CVE-2026-132412",
                "https://willenborg.dev/blog/missed-a-spot/"
            ),
            (
                L10n.t("内核利用", "Kernel exploit"),
                "lara · lara-f2",
                "https://github.com/Ping-2o/lara-f2"
            ),
            (
                L10n.t("偏移配置", "Offsets profiles"),
                "ios-offsets-db",
                "https://github.com/Ping-2o/ios-offsets-db"
            ),
            (
                L10n.t("沙盒扩展", "Sandbox extension"),
                "rooootdev/lara",
                "https://github.com/rooootdev/lara"
            ),
            (
                L10n.t("上游许可", "Upstream license"),
                "Terminus · GPL-3.0",
                "https://github.com/Revealer-team/Terminus"
            ),
        ]
    }

    private func creditRow(title: String, name: String, url: String) -> some View {
        Link(destination: URL(string: url)!) {
            HStack(spacing: 0) {
                Text(title)
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Text(name)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.primary.opacity(0.78))
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(.secondary.opacity(0.8))
                    .padding(.leading, 3)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, 2)
    }

    private var appVersion: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return build.isEmpty ? short : "\(short) (\(build))"
    }
}

// MARK: - 终端日志视图

struct LogPalette {
    let text: UIColor
    let secondary: UIColor
    let dim: UIColor
    let green: UIColor
    let amber: UIColor
    let red: UIColor
}

/// 可自由选取段落的日志视图（UITextView 包一层）：支持拖拽选取、跨行复制、长按调系统菜单。
struct SelectableLogView: UIViewRepresentable {
    let attributed: NSAttributedString
    let cursorColor: UIColor

    final class Coordinator {
        weak var textView: UITextView?
        var cursorColor: UIColor = .systemGreen
        var timer: Timer?
        var phaseOn = true

        func start() {
            guard timer == nil else { return }
            let t = Timer(timeInterval: 0.55, repeats: true) { [weak self] _ in
                self?.tick()
            }
            RunLoop.main.add(t, forMode: .common)
            timer = t
        }

        func stop() {
            timer?.invalidate()
            timer = nil
        }

        func tick() {
            guard let tv = textView else { return }
            let len = tv.textStorage.length
            guard len > 0, tv.textStorage.string.hasSuffix("▊") else { return }
            phaseOn.toggle()
            let visible = tv.selectedRange.length > 0 || phaseOn
            tv.textStorage.addAttribute(
                .foregroundColor,
                value: visible ? cursorColor : cursorColor.withAlphaComponent(0),
                range: NSRange(location: len - 1, length: 1)
            )
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UITextView {
        let tv = UITextView()
        tv.isEditable = false
        tv.isSelectable = true
        tv.isScrollEnabled = true
        tv.backgroundColor = .clear
        tv.alwaysBounceVertical = true
        tv.textContainerInset = UIEdgeInsets(top: 12, left: 10, bottom: 10, right: 12)
        tv.textContainer.lineFragmentPadding = 0
        tv.autocorrectionType = .no
        tv.autocapitalizationType = .none
        tv.spellCheckingType = .no
        tv.dataDetectorTypes = []
        tv.contentInsetAdjustmentBehavior = .never
        tv.showsVerticalScrollIndicator = true
        context.coordinator.textView = tv
        context.coordinator.cursorColor = cursorColor
        context.coordinator.start()
        return tv
    }

    func updateUIView(_ tv: UITextView, context: Context) {
        context.coordinator.cursorColor = cursorColor
        guard !(tv.attributedText ?? NSAttributedString()).isEqual(to: attributed) else { return }
        let maxBefore = max(-tv.adjustedContentInset.top, tv.contentSize.height - tv.bounds.height + tv.adjustedContentInset.bottom)
        let wasNearBottom = tv.contentOffset.y >= maxBefore - 32
        tv.attributedText = attributed
        if wasNearBottom {
            tv.layoutIfNeeded()
            let maxAfter = max(-tv.adjustedContentInset.top, tv.contentSize.height - tv.bounds.height + tv.adjustedContentInset.bottom)
            tv.setContentOffset(CGPoint(x: 0, y: maxAfter), animated: false)
        }
    }

    static func dismantleUIView(_ uiView: UITextView, coordinator: Coordinator) {
        coordinator.stop()
    }
}

// MARK: - 动态效果组件

/// 呼吸圆点：明暗呼吸 + 外圈光晕扩散。
struct BlinkingDot: View {
    let tint: Color

    var body: some View {
        ZStack {
            PulseHalo(tint: tint, diameter: 6, spread: 2.6, duration: 1.8)
            Circle()
                .fill(tint)
                .frame(width: 6, height: 6)
                .opacity(0.55)
                .modifier(BreathingScale(low: 0.82, high: 1.0, duration: 1.5))
        }
        .frame(width: 6, height: 6)
    }
}

/// 外圈光晕扩散：一圈从本体向外扩散并淡出，循环往复。
struct PulseHalo: View {
    let tint: Color
    var diameter: CGFloat = 44
    var spread: CGFloat = 1.7
    var duration: Double = 2.0
    var lineWidth: CGFloat = 1.6
    @State private var expand = false

    var body: some View {
        Circle()
            .stroke(tint.opacity(0.55), lineWidth: lineWidth)
            .frame(width: diameter, height: diameter)
            .scaleEffect(expand ? spread : 1.0)
            .opacity(expand ? 0 : 0.85)
            .animation(.easeOut(duration: duration).repeatForever(autoreverses: false), value: expand)
            .onAppear { expand = true }
    }
}

/// 呼吸式缩放。
struct BreathingScale: ViewModifier {
    let low: CGFloat
    let high: CGFloat
    let duration: Double
    var active: Bool = true
    @State private var small = true

    func body(content: Content) -> some View {
        content
            .scaleEffect(active ? (small ? low : high) : 1.0)
            .animation(active ? .easeInOut(duration: duration).repeatForever(autoreverses: true) : .default, value: small)
            .onAppear { small = false }
            .onChange(of: active) { _ in small.toggle() }
    }
}

/// 终端方块光标：绿色实心长方块，约 0.55s 亮灭一次。
struct BlockCursor: View {
    let tint: Color
    var width: CGFloat = 7
    var height: CGFloat = 12.5
    @State private var visible = true

    private let timer = Timer.publish(every: 0.55, on: .main, in: .common).autoconnect()

    var body: some View {
        RoundedRectangle(cornerRadius: 1.2, style: .continuous)
            .fill(tint)
            .frame(width: width, height: height)
            .alignmentGuide(.firstTextBaseline) { d in d[.bottom] - 1 }
            .opacity(visible ? 1 : 0)
            .onReceive(timer) { _ in
                visible.toggle()
            }
    }
}

