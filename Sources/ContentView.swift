import SwiftUI
import UIKit

struct ContentView: View {
    @ObservedObject private var mgr = BypassManager.shared
    @Environment(\.colorScheme) private var colorScheme
    @State private var showLogs = false

    private var inverseBackground: Color {
        Color(uiColor: .systemBackground)
    }

    private var pageBackground: some View {
        ZStack {
            Color(uiColor: .systemBackground).ignoresSafeArea()

            RadialGradient(
                colors: [
                    Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.055),
                    Color.clear
                ],
                center: .topLeading,
                startRadius: 0,
                endRadius: 460
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [
                    Color.primary.opacity(colorScheme == .dark ? 0.045 : 0.03),
                    Color.clear
                ],
                center: .bottomTrailing,
                startRadius: 0,
                endRadius: 380
            )
            .ignoresSafeArea()
        }
    }

    private var statusIcon: String {
        switch mgr.phase {
        case .preparing: return "gearshape.fill"
        case .ready: return "lock.open.fill"
        case .running: return "bolt.fill"
        case .done: return "checkmark.shield.fill"
        case .failed: return "exclamationmark.triangle.fill"
        }
    }

    private var bypassedCount: Int {
        mgr.apps.filter { $0.bypassed }.count
    }

    var body: some View {
        ZStack {
            pageBackground

            ScrollView {
                VStack(spacing: 16) {
                    header
                    statusCard
                    actionButton

                    if !mgr.apps.isEmpty {
                        appSection
                    }

                    Text("每次侧载新应用后，再点一次即可。")
                        .font(.footnote)
                        .foregroundStyle(.secondary.opacity(0.75))
                        .multilineTextAlignment(.center)
                        .padding(.top, 2)
                        .padding(.bottom, 22)
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
            }
        }
        .onAppear { mgr.bootstrap() }
        .sheet(isPresented: $showLogs) {
            LogSheet(text: mgr.logText)
        }
    }

    private var appMark: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.primary)

            Text("3")
                .font(.system(size: 31, weight: .black, design: .rounded))
                .foregroundStyle(inverseBackground)
                .offset(y: -1)

            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(inverseBackground)
                .frame(width: 42, height: 4)
                .rotationEffect(.degrees(-45))
        }
        .frame(width: 52, height: 52)
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.primary.opacity(0.12), lineWidth: 1)
        )
    }

    private var header: some View {
        HStack(spacing: 13) {
            appMark

            VStack(alignment: .leading, spacing: 3) {
                Text("Unlimit3")
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text("解除免费 ID 侧载 3 个应用限制")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            Spacer(minLength: 6)

            Button {
                showLogs = true
            } label: {
                Image(systemName: "terminal")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 36, height: 36)
                    .background(Color.primary.opacity(0.06), in: Circle())
            }
            .accessibilityLabel("运行日志")
        }
        .padding(.top, 4)
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: statusIcon)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.primary)
                    .frame(width: 30, height: 30)
                    .background(Color.primary.opacity(0.08), in: Circle())

                Text(mgr.statusTitle)
                    .font(.headline)
                    .foregroundStyle(.primary)

                Spacer()

                if mgr.phase == .running || mgr.phase == .preparing {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.primary)
                }
            }

            Text(mgr.statusDetail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if mgr.phase == .running {
                ProgressView(value: min(max(mgr.progress, 0), 1))
                    .progressViewStyle(.linear)
                    .tint(.primary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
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
                        .tint(inverseBackground)
                } else {
                    Image(systemName: mgr.phase == .done ? "arrow.clockwise" : "lock.open.fill")
                        .font(.system(size: 17, weight: .bold))
                }

                Text(mgr.actionTitle)
                    .font(.system(size: 18, weight: .bold))
            }
            .foregroundStyle(inverseBackground)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                Color.primary,
                in: RoundedRectangle(cornerRadius: 17, style: .continuous)
            )
            .shadow(color: Color.primary.opacity(mgr.canTapAction ? 0.18 : 0), radius: 18, y: 8)
        }
        .buttonStyle(.plain)
        .disabled(!mgr.canTapAction)
        .opacity(mgr.canTapAction ? 1 : 0.45)
    }

    private var appSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("侧载应用")
                    .font(.headline)
                    .foregroundStyle(.primary)
                Spacer()
                Text("已解除 \(bypassedCount)/\(mgr.apps.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 2)

            VStack(spacing: 0) {
                ForEach(Array(mgr.apps.enumerated()), id: \.element.id) { index, app in
                    appRow(app)
                    if index < mgr.apps.count - 1 {
                        Divider()
                            .overlay(Color.primary.opacity(0.08))
                            .padding(.leading, 58)
                    }
                }
            }
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.primary.opacity(0.07), lineWidth: 1)
            )
        }
    }

    private func appRow(_ app: BypassApp) -> some View {
        HStack(spacing: 12) {
            if let icon = app.icon {
                Image(uiImage: icon)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 40, height: 40)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                Image(systemName: "app.fill")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 40, height: 40)
                    .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(app.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(app.bundleID)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary.opacity(0.85))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if app.bypassed {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.primary)
            } else {
                Text("待处理")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.primary.opacity(0.07), in: Capsule())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
}

struct LogSheet: View {
    let text: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(text.isEmpty ? "暂无日志" : text)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
            }
            .background(Color(uiColor: .systemBackground))
            .navigationTitle("运行日志")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if !text.isEmpty {
                        Button("复制") {
                            UIPasteboard.general.string = text
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
