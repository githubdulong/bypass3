import SwiftUI
import UIKit

struct ContentView: View {
    @ObservedObject private var mgr = BypassManager.shared
    @Environment(\.colorScheme) private var colorScheme

    private var blue: Color { Color(uiColor: .systemBlue) }
    private var indigo: Color { Color(uiColor: .systemIndigo) }
    private var green: Color { Color(uiColor: .systemGreen) }
    private var orange: Color { Color(uiColor: .systemOrange) }
    private var red: Color { Color(uiColor: .systemRed) }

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
        case .ready: return "lock.open.fill"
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

    var body: some View {
        ZStack {
            background

            ScrollView {
                VStack(spacing: 16) {
                    header
                    statusCard
                    actionButton

                    if !mgr.apps.isEmpty {
                        appSection
                    }

                    consoleCard

                    footer
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 26)
            }
        }
        .onAppear { mgr.bootstrap() }
    }

    private var background: some View {
        ZStack {
            Color(uiColor: .systemGroupedBackground).ignoresSafeArea()

            Circle()
                .fill(blue.opacity(colorScheme == .dark ? 0.22 : 0.13))
                .frame(width: 360, height: 360)
                .blur(radius: 80)
                .offset(x: 150, y: -310)

            Circle()
                .fill(Color(uiColor: .systemRed).opacity(colorScheme == .dark ? 0.18 : 0.10))
                .frame(width: 330, height: 330)
                .blur(radius: 90)
                .offset(x: -170, y: 120)
        }
        .ignoresSafeArea()
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(colorScheme == .dark ? "BrandMarkDark" : "BrandMarkLight")
                .resizable()
                .scaledToFill()
                .frame(width: 58, height: 58)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.white.opacity(colorScheme == .dark ? 0.12 : 0.55), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.35 : 0.15), radius: 12, y: 7)

            VStack(alignment: .leading, spacing: 3) {
                Text("Unlimit3")
                    .font(.system(size: 29, weight: .heavy, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text("解除免费 ID 侧载 3 个应用限制")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
            }

            Spacer(minLength: 4)

            statusPill
        }
        .padding(.top, 4)
    }

    private var statusPill: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(statusTint)
                .frame(width: 7, height: 7)
                .shadow(color: statusTint.opacity(0.55), radius: 4)

            Text(statusPillText)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().stroke(Color.primary.opacity(0.07), lineWidth: 1))
    }

    private var statusPillText: String {
        switch mgr.phase {
        case .preparing: return "准备中"
        case .ready: return "已就绪"
        case .running: return "运行中"
        case .done: return "已完成"
        case .failed: return "需重试"
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 13) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [statusTint.opacity(0.26), statusTint.opacity(0.10)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Circle()
                        .stroke(statusTint.opacity(0.22), lineWidth: 1)

                    Image(systemName: statusIcon)
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(statusTint)
                }
                .frame(width: 48, height: 48)

                VStack(alignment: .leading, spacing: 5) {
                    Text(mgr.statusTitle)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)

                    Text(mgr.statusDetail)
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if mgr.phase == .running || mgr.phase == .preparing {
                ProgressView(value: min(max(mgr.progress, 0), 1))
                    .progressViewStyle(.linear)
                    .tint(statusTint)
            }

            if !mgr.apps.isEmpty {
                HStack(spacing: 10) {
                    statTile(
                        icon: "shippingbox.fill",
                        value: "\(mgr.apps.count)",
                        label: "侧载应用",
                        tint: blue
                    )
                    statTile(
                        icon: "checkmark.seal.fill",
                        value: "\(bypassedCount)",
                        label: "已解除",
                        tint: green
                    )
                    if pendingCount > 0 {
                        statTile(
                            icon: "clock.fill",
                            value: "\(pendingCount)",
                            label: "待处理",
                            tint: orange
                        )
                    }
                }
            }
        }
        .padding(17)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? 0.16 : 0.65),
                            statusTint.opacity(0.16),
                            Color.clear
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.07), radius: 20, y: 10)
    }

    private func statTile(icon: String, value: String, label: String, tint: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 26, height: 26)
                .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 0) {
                Text(value)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                Text(label)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.primary.opacity(0.05), lineWidth: 1)
        )
    }

    private var actionButton: some View {
        Button {
            mgr.oneTapBypass()
        } label: {
            HStack(spacing: 9) {
                if mgr.phase == .running {
                    ProgressView()
                        .controlSize(.small)
                        .tint(blue)
                } else {
                    Image(systemName: mgr.phase == .done ? "arrow.triangle.2.circlepath" : "lock.open.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(blue)
                }

                Text(mgr.actionTitle)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(blue)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                LinearGradient(
                    colors: [
                        blue.opacity(colorScheme == .dark ? 0.26 : 0.15),
                        indigo.opacity(colorScheme == .dark ? 0.18 : 0.11)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 19, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 19, style: .continuous)
                    .stroke(blue.opacity(colorScheme == .dark ? 0.38 : 0.24), lineWidth: 1)
            )
            .shadow(color: blue.opacity(mgr.canTapAction ? 0.12 : 0), radius: 14, y: 7)
        }
        .buttonStyle(.plain)
        .disabled(!mgr.canTapAction)
        .opacity(mgr.canTapAction ? 1 : 0.48)
    }

    private var appSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("侧载应用", systemImage: "square.stack.3d.up.fill")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)

                Spacer()

                Text("已解除 \(bypassedCount)/\(mgr.apps.count)")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(green)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(green.opacity(0.12), in: Capsule())
            }
            .padding(.horizontal, 2)

            VStack(spacing: 0) {
                ForEach(Array(mgr.apps.enumerated()), id: \.element.id) { index, app in
                    appRow(app)

                    if index < mgr.apps.count - 1 {
                        Divider()
                            .overlay(Color.primary.opacity(0.07))
                            .padding(.leading, 66)
                    }
                }
            }
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.primary.opacity(0.06), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.20 : 0.05), radius: 15, y: 7)
        }
    }

    private func appRow(_ app: BypassApp) -> some View {
        HStack(spacing: 12) {
            if let icon = app.icon {
                Image(uiImage: icon)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                    )
            } else {
                Image(systemName: "app.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
                    .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(app.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(app.bundleID)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary.opacity(0.85))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if app.bypassed {
                ZStack {
                    Circle()
                        .fill(green.opacity(0.14))
                    Circle()
                        .stroke(green.opacity(0.26), lineWidth: 1)
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(green)
                }
                .frame(width: 29, height: 29)
            } else {
                Text("待处理")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(orange)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(orange.opacity(0.13), in: Capsule())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private var consoleCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Circle().fill(Color(red: 1.0, green: 0.27, blue: 0.23)).frame(width: 8, height: 8)
                    Circle().fill(Color(red: 1.0, green: 0.74, blue: 0.18)).frame(width: 8, height: 8)
                    Circle().fill(Color(red: 0.20, green: 0.82, blue: 0.46)).frame(width: 8, height: 8)
                }

                Text("LIVE CONSOLE")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color(red: 0.58, green: 0.85, blue: 1.0))

                Text("\(logLines.count) lines")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color.white.opacity(0.36))

                Spacer()

                Button {
                    UIPasteboard.general.string = mgr.logText
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "doc.on.doc")
                        Text("复制")
                    }
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Color.white.opacity(0.72))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.08), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.15),
                            Color(red: 0.25, green: 0.72, blue: 1.0).opacity(0.25),
                            Color.clear
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: 1)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 5) {
                        if logLines.isEmpty {
                            Text("等待运行日志…")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(Color.white.opacity(0.35))
                                .padding(.vertical, 8)
                        } else {
                            ForEach(Array(logLines.enumerated()), id: \.offset) { index, line in
                                HStack(alignment: .top, spacing: 6) {
                                    Text("›")
                                        .foregroundStyle(Color(red: 0.35, green: 0.78, blue: 1.0).opacity(0.55))
                                    Text(line)
                                        .foregroundStyle(logColor(for: line))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .id(index)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(13)
                }
                .frame(height: 190)
                .onChange(of: logLines.count) { _ in
                    guard let last = logLines.indices.last else { return }
                    withAnimation(.easeOut(duration: 0.15)) {
                        proxy.scrollTo(last, anchor: .bottom)
                    }
                }
            }
        }
        .background(
            ZStack {
                Color(red: 0.035, green: 0.043, blue: 0.070)

                RadialGradient(
                    colors: [
                        Color(red: 0.12, green: 0.48, blue: 1.0).opacity(0.20),
                        Color.clear
                    ],
                    center: .topLeading,
                    startRadius: 0,
                    endRadius: 260
                )

                RadialGradient(
                    colors: [
                        Color(red: 1.0, green: 0.16, blue: 0.35).opacity(0.13),
                        Color.clear
                    ],
                    center: .bottomTrailing,
                    startRadius: 0,
                    endRadius: 220
                )
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color(red: 0.35, green: 0.78, blue: 1.0).opacity(0.28),
                            Color.white.opacity(0.06),
                            Color(red: 1.0, green: 0.20, blue: 0.40).opacity(0.20)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.22), radius: 18, y: 9)
    }

    private func logColor(for line: String) -> Color {
        let lower = line.lowercased()
        if lower.contains("failed") || lower.contains("error") || lower.contains("refusing") || lower.contains("unavailable") {
            return Color(red: 1.0, green: 0.47, blue: 0.52)
        }
        if lower.contains("escaped") || lower.contains("ready") || lower.contains("success") || lower.contains("done") {
            return Color(red: 0.48, green: 0.95, blue: 0.64)
        }
        if lower.contains("warn") {
            return Color(red: 1.0, green: 0.82, blue: 0.42)
        }
        if line.hasPrefix("(sbx)") {
            return Color(red: 0.56, green: 0.88, blue: 1.0)
        }
        if line.hasPrefix("(ds)") {
            return Color(red: 0.78, green: 0.82, blue: 1.0)
        }
        return Color.white.opacity(0.70)
    }

    private var footer: some View {
        VStack(spacing: 6) {
            Text("每次侧载新应用后，再点一次即可。")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Text("Unlimit3 1.0.2")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(.tertiary)
        }
        .padding(.top, 2)
    }
}
