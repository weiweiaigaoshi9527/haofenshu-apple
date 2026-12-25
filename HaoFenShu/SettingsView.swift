import SwiftUI

struct SettingsView: View {

    @EnvironmentObject private var app: AppState
    @State private var showChildren = false

    private var version: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                accountCard
                childrenCard
                dataCard
                aboutCard
                logoutButton
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
            .frame(maxWidth: 820)
            .frame(maxWidth: .infinity)
        }
        .background(HFTheme.bg)
#if os(iOS)
        .navigationTitle("我的")
        .navigationBarTitleDisplayMode(.inline)
#endif
        .sheet(isPresented: $showChildren) {
            ChildPickerView()
                .environmentObject(app)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("设置")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(HFTheme.text)
            Text("账号、孩子、本地缓存与关于")
                .font(.system(size: 11.5))
                .foregroundStyle(HFTheme.subtext)
        }
    }

    // MARK: 账号

    private var accountCard: some View {
        SectionCard("当前账号", subtitle: nil) {
            HStack(spacing: 13) {
                AvatarView(name: app.user?.displayName ?? "同学", size: 48)
                VStack(alignment: .leading, spacing: 4) {
                    Text(app.user?.displayName ?? "未登录")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(HFTheme.text)
                    Text(app.user?.subtitle ?? "")
                        .font(.system(size: 11.5))
                        .foregroundStyle(HFTheme.subtext)
                    if let school = app.user?.schoolName, !school.isEmpty {
                        Text(school)
                            .font(.system(size: 11))
                            .foregroundStyle(HFTheme.subtext.opacity(0.85))
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Text("登录账号")
                        .font(.system(size: 9.5))
                        .foregroundStyle(HFTheme.subtext)
                    Text(maskedLogin)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(HFTheme.text)
                }
            }
        }
    }

    private var maskedLogin: String {
        let name = app.loginName
        guard name.count > 4 else { return name.isEmpty ? "—" : name }
        let prefix = name.prefix(3)
        let suffix = name.suffix(2)
        return "\(prefix)****\(suffix)"
    }

    // MARK: 孩子

    private var childrenCard: some View {
        SectionCard("孩子 / 关联学生", subtitle: app.children.isEmpty ? nil : "\(app.children.count) 个") {
            VStack(alignment: .leading, spacing: 10) {
                if app.children.isEmpty {
                    Text("点击下方按钮读取账号绑定的孩子列表。")
                        .font(.system(size: 11.5))
                        .foregroundStyle(HFTheme.subtext)
                } else {
                    ForEach(app.children) { child in
                        HStack(spacing: 10) {
                            AvatarView(name: child.displayName, size: 32)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(child.displayName)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(HFTheme.text)
                                Text(child.subtitle)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(HFTheme.subtext)
                            }
                            Spacer()
                            if child.studentId == app.user?.studentId {
                                Text("当前")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(HFTheme.accent)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(HFTheme.accentSoft)
                                    .clipShape(Capsule())
                            } else {
                                Button("切换") {
                                    Task { await app.switchChild(child) }
                                }
                                .font(.system(size: 11))
                                .buttonStyle(.bordered)
                            }
                        }
                        .padding(.vertical, 3)
                    }
                }

                Button {
                    Task { await app.loadChildren() }
                    showChildren = true
                } label: {
                    Label("切换孩子 / 账号", systemImage: "arrow.left.arrow.right")
                        .font(.system(size: 11.5))
                }
                .buttonStyle(.bordered)
            }
        }
        .task {
            if app.children.isEmpty { await app.loadChildren() }
        }
    }

    // MARK: 数据

    private var dataCard: some View {
        SectionCard("本地数据", subtitle: nil) {
            VStack(spacing: 11) {
                MetricRow(title: "本地存档大小", value: ArchiveStore.sizeText())
                MetricRow(title: "已加载考试", value: "\(app.exams.count) 场")
                HStack(spacing: 9) {
                    Button {
                        Task { await app.loadExams(showError: true) }
                    } label: {
                        Label("刷新成绩", systemImage: "arrow.clockwise")
                            .font(.system(size: 11.5))
                    }
                    .buttonStyle(.bordered)

                    Button {
                        app.clearCache()
                    } label: {
                        Label("清理缓存", systemImage: "trash")
                            .font(.system(size: 11.5))
                            .foregroundStyle(HFTheme.red)
                    }
                    .buttonStyle(.bordered)
                }
                .padding(.top, 2)
                Text("清理缓存只删除这台设备上的离线存档，不影响官方数据。")
                    .font(.system(size: 10))
                    .foregroundStyle(HFTheme.subtext.opacity(0.85))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: 关于

    private var aboutCard: some View {
        SectionCard("关于好分数", subtitle: "版本 \(version)") {
            VStack(alignment: .leading, spacing: 9) {
                Text("好分数 · Mac / iPhone 原生版，用于查看历次考试成绩、班级与年级排名、各科成绩和错题。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(HFTheme.subtext)
                    .fixedSize(horizontal: false, vertical: true)

                Text("本程序是第三方客户端，只代你向好分数官方服务器发起与你账号手机 App 相同的查询请求，不修改任何成绩，也不会把数据上传到其它服务。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(HFTheme.subtext)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 14) {
                    if let url = URL(string: "https://www.haofenshu.com") {
                        Link(destination: url) {
                            Label("好分数官网", systemImage: "safari")
                                .font(.system(size: 11.5))
                        }
                    }
                    Text("数据来源：hfs-be.yunxiao.com")
                        .font(.system(size: 10))
                        .foregroundStyle(HFTheme.subtext.opacity(0.8))
                }
                .padding(.top, 2)
            }
        }
    }

    private var logoutButton: some View {
        Button(role: .destructive) {
            app.logout()
        } label: {
            Text("退出登录")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(HFTheme.red)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(HFTheme.red.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(HFTheme.red.opacity(0.25), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 孩子选择

struct ChildPickerView: View {

    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("切换孩子 / 账号")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(HFTheme.text)
                    Text("选择要查看成绩的孩子")
                        .font(.system(size: 11))
                        .foregroundStyle(HFTheme.subtext)
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(HFTheme.subtext)
                        .frame(width: 26, height: 26)
                        .background(HFTheme.cardAlt)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }

            if app.childrenLoading {
                LoadingHint(text: "正在读取孩子列表…")
            } else if app.children.isEmpty {
                EmptyHint(icon: "person.2", title: "没有关联学生", message: "这个账号没有绑定其他孩子。")
                Button {
                    Task { await app.loadChildren() }
                } label: {
                    Label("重新读取", systemImage: "arrow.clockwise")
                        .font(.system(size: 11.5))
                }
                .buttonStyle(.bordered)
            } else {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(app.children) { child in
                            Button {
                                Task {
                                    await app.switchChild(child)
                                    dismiss()
                                }
                            } label: {
                                HStack(spacing: 11) {
                                    AvatarView(name: child.displayName, size: 38)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(child.displayName)
                                            .font(.system(size: 13.5, weight: .medium))
                                            .foregroundStyle(HFTheme.text)
                                        Text(child.subtitle)
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(HFTheme.subtext)
                                    }
                                    Spacer()
                                    if child.studentId == app.user?.studentId {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 16))
                                            .foregroundStyle(HFTheme.accent)
                                    } else {
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundStyle(HFTheme.subtext.opacity(0.6))
                                    }
                                }
                                .padding(11)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(HFTheme.cardAlt)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .frame(maxHeight: 360)
            }

            Text("官方只对账号本人开放排名、答题卡与逐题作答；切换到其他孩子时，这些数据会显示为受限。")
                .font(.system(size: 10))
                .foregroundStyle(HFTheme.subtext.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
#if os(macOS)
        .frame(width: 400)
#endif
        .background(HFTheme.bg)
        .task {
            if app.children.isEmpty { await app.loadChildren() }
        }
    }
}
