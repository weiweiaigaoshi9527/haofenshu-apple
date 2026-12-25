import SwiftUI

struct RootView: View {

    @EnvironmentObject private var app: AppState
    @State private var section: AppState.Section = .exams
    @State private var showChildren = false

    private var scheme: ColorScheme {
#if os(macOS)
        .dark
#else
        .light
#endif
    }

    var body: some View {
        ZStack {
            if app.phase == .login {
                LoginView()
            } else {
                mainShell
            }

            if let toast = app.toast, !toast.isEmpty {
                toastView(toast)
            }
        }
        .task { await app.bootstrap() }
        .preferredColorScheme(scheme)
        .sheet(isPresented: $showChildren) {
            ChildPickerView()
                .environmentObject(app)
        }
    }

    // MARK: - 主界面

    private var mainShell: some View {
#if os(macOS)
        HStack(spacing: 0) {
            sidebar
                .frame(width: 228)
                .background(HFTheme.sidebar)

            Rectangle()
                .fill(HFTheme.stroke)
                .frame(width: 1)

            ZStack {
                HFTheme.bg
                if let exam = app.selectedExam {
                    ExamDetailView(exam: exam)
                        .id(exam.examId)
                } else {
                    switch section {
                    case .exams: ExamListView()
                    case .trend: TrendView()
                    case .rank: RankView()
                    case .settings: SettingsView()
                    }
                }
            }
        }
#else
        TabView(selection: $section) {
            NavigationStack { ExamListView() }
                .tabItem { Label("成绩", systemImage: "chart.bar.fill") }
                .tag(AppState.Section.exams)

            NavigationStack { TrendView() }
                .tabItem { Label("趋势", systemImage: "chart.line.uptrend.xyaxis") }
                .tag(AppState.Section.trend)

            NavigationStack { RankView() }
                .tabItem { Label("排名", systemImage: "list.number") }
                .tag(AppState.Section.rank)

            NavigationStack { SettingsView() }
                .tabItem { Label("我的", systemImage: "person.crop.circle") }
                .tag(AppState.Section.settings)
        }
        .tint(HFTheme.accent)
#endif
    }

    // MARK: - Mac 侧栏

#if os(macOS)
    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                BrandMark(size: 30)
                Text("好分数")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(HFTheme.text)
                Spacer()
                Text("Mac")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(HFTheme.subtext)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(HFTheme.cardAlt)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            .padding(.horizontal, 16)
            .padding(.top, 18)
            .padding(.bottom, 20)

            VStack(spacing: 4) {
                ForEach(AppState.Section.allCases) { item in
                    sidebarButton(item)
                }
            }
            .padding(.horizontal, 10)

            Spacer(minLength: 12)

            accountFooter
        }
    }

    private func sidebarButton(_ item: AppState.Section) -> some View {
        let active = app.selectedExam == nil && section == item
        return Button {
            if app.selectedExam != nil { app.closeExam() }
            section = item
        } label: {
            HStack(spacing: 10) {
                Image(systemName: item.icon)
                    .font(.system(size: 13))
                    .frame(width: 19)
                Text(item.title)
                    .font(.system(size: 13, weight: active ? .semibold : .regular))
                Spacer(minLength: 0)
            }
            .foregroundStyle(active ? HFTheme.accent : HFTheme.subtext)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(active ? HFTheme.accentSoft : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var accountFooter: some View {
        VStack(alignment: .leading, spacing: 11) {
            Rectangle()
                .fill(HFTheme.stroke)
                .frame(height: 1)

            HStack(spacing: 10) {
                AvatarView(name: app.user?.displayName ?? "同学", size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.user?.displayName ?? "未登录")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(HFTheme.text)
                        .lineLimit(1)
                    Text(app.user?.subtitle ?? "")
                        .font(.system(size: 10.5))
                        .foregroundStyle(HFTheme.subtext)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }

            Button {
                Task { await app.loadChildren() }
                showChildren = true
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 10.5, weight: .semibold))
                    Text("切换孩子 / 账号")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(HFTheme.accent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(HFTheme.accentSoft)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .stroke(HFTheme.accent.opacity(0.3), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            Button {
                app.logout()
            } label: {
                Text("退出登录")
                    .font(.system(size: 11.5))
                    .foregroundStyle(HFTheme.subtext)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 16)
        .padding(.top, 4)
    }
#endif

    // MARK: - Toast

    private func toastView(_ text: String) -> some View {
        VStack {
            Spacer()
            Text(text)
                .font(.system(size: 12.5))
                .foregroundStyle(HFTheme.text)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(HFTheme.cardAlt)
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(HFTheme.accent.opacity(0.35), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.18), radius: 10, y: 4)
                .padding(.bottom, 24)
        }
        .allowsHitTesting(false)
        .transition(.opacity)
    }
}
