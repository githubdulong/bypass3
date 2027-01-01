import SwiftUI

struct ContentView: View {
    @ObservedObject private var mgr = BypassManager.shared
    @State private var showLogs = false

    private var background: some View {
        LinearGradient(
            colors: [
                Color(red: 0.02, green: 0.06, blue: 0.09),
                Color(red: 0.03, green: 0.12, blue: 0.11),
                Color(red: 0.02, green: 0.08, blue: 0.07)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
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

    private var statusColor: Color {
        switch mgr.phase {
        case .preparing, .running: return .green
        case .ready: return .mint
        case .done: return .green
        case .failed: return .orange
        }
    }

    private var bypassedCount: Int {
        mgr.apps.filter { $0.bypassed }.count
    }

    var body: some View {
        ZStack {
            background

            ScrollView {
                VStack(spacing: 18) {
                    header
                    statusCard
                    actionButton

                    if !mgr.apps.isEmpty {
                        appSection
                    }

                    Text("每次侧载新应用后，再点一次「破三」即可。")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.42))
                        .multilineTextAlignment(.center)
                        .padding(.top, 2)
                        .padding(.bottom, 20)
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { mgr.bootstrap() }
        .sheet(isPresented: $showLogs) {
            LogSheet(text: mgr.logText)
        }
    }

    private var header: some View {
        HStack(spacing: 13) {
            Image("BrandMark")
                .resizable()
                .scaledToFill()
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text("破三")
                    .font(.system(size: 29, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                Text("解除 3 个应用限制")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.48))
            }

            Spacer()

            Button {
                showLogs = true
            } label: {
                Image(systemName: "terminal")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.62))
                    .frame(width: 36, height: 36)
                    .background(Color.white.opacity(0.06), in: Circle())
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
                    .foregroundStyle(statusColor)
                    .frame(width: 30, height: 30)
                    .background(statusColor.opacity(0.14), in: Circle())

                Text(mgr.statusTitle)
                    .font(.headline)
                    .foregroundStyle(.white)

                Spacer()

                if mgr.phase == .running || mgr.phase == .preparing {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.green)
                }
            }

            Text(mgr.statusDetail)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.58))
                .fixedSize(horizontal: false, vertical: true)

            if mgr.phase == .running {
                ProgressView(value: min(max(mgr.progress, 0), 1))
                    .progressViewStyle(.linear)
                    .tint(.green)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.07), lineWidth: 1)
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
                        .tint(.black)
                } else {
                    Image(systemName: mgr.phase == .done ? "arrow.clockwise" : "lock.open.fill")
                        .font(.system(size: 17, weight: .bold))
                }

                Text(mgr.actionTitle)
                    .font(.system(size: 18, weight: .bold))
            }
            .foregroundStyle(.black.opacity(0.88))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                LinearGradient(
                    colors: [Color(red: 0.52, green: 0.98, blue: 0.66), Color(red: 0.31, green: 0.83, blue: 0.55)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 17, style: .continuous)
            )
            .shadow(color: Color.green.opacity(mgr.canTapAction ? 0.22 : 0), radius: 18, y: 8)
        }
        .buttonStyle(.plain)
        .disabled(!mgr.canTapAction)
        .opacity(mgr.canTapAction ? 1 : 0.5)
    }

    private var appSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("侧载应用")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                Text("已破三 \(bypassedCount)/\(mgr.apps.count)")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.48))
            }
            .padding(.horizontal, 2)

            VStack(spacing: 0) {
                ForEach(Array(mgr.apps.enumerated()), id: \.element.id) { index, app in
                    appRow(app)
                    if index < mgr.apps.count - 1 {
                        Divider()
                            .overlay(Color.white.opacity(0.06))
                            .padding(.leading, 58)
                    }
                }
            }
            .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(0.06), lineWidth: 1)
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
                    .foregroundStyle(.white.opacity(0.55))
                    .frame(width: 40, height: 40)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(app.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(app.bundleID)
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.42))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if app.bypassed {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.green)
            } else {
                Text("待处理")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.orange.opacity(0.14), in: Capsule())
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
                    .foregroundStyle(.white.opacity(0.72))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
            }
            .background(Color(red: 0.02, green: 0.06, blue: 0.08))
            .navigationTitle("运行日志")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
