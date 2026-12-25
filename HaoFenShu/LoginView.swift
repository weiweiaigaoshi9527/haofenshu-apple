import SwiftUI

// MARK: - 品牌图标

struct BrandMark: View {

    var size: CGFloat = 56

    var body: some View {
        Image("Logo")
            .resizable()
            .interpolation(.high)
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            )
    }
}

// MARK: - 登录页

struct LoginView: View {

    @EnvironmentObject private var app: AppState

    private enum Field: Hashable {
        case name
        case password
    }

    @State private var name = ""
    @State private var password = ""
    @State private var role = 2
    @State private var remember = true
    @FocusState private var focused: Field?

    var body: some View {
        ZStack {
            HFTheme.bg.ignoresSafeArea()
            RadialGradient(
                colors: [HFTheme.accent.opacity(0.12), Color.clear],
                center: .top,
                startRadius: 20,
                endRadius: 620
            )
            .ignoresSafeArea()

#if os(macOS)
            ScrollView {
                card
                    .frame(maxWidth: 420)
                    .padding(.horizontal, 32)
                    .padding(.vertical, 48)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
#else
            ScrollView {
                VStack(spacing: 0) {
                    header
                        .padding(.top, 56)
                        .padding(.bottom, 28)
                    card
                        .padding(.horizontal, 20)
                    Text("第三方客户端 · 只读取你自己账号的成绩")
                        .font(.system(size: 11))
                        .foregroundStyle(HFTheme.subtext)
                        .padding(.top, 22)
                        .padding(.bottom, 36)
                }
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
#endif
        }
        .onAppear(perform: prefill)
    }

    private var isMac: Bool {
#if os(macOS)
        true
#else
        false
#endif
    }

    private func prefill() {
        name = app.loginName
        role = app.roleType
        remember = app.remember
        if password.isEmpty {
            password = Keychain.get("password") ?? ""
        }
        if name.isEmpty { focused = .name } else { focused = .password }
    }

    // MARK: 头部

    private var header: some View {
        VStack(spacing: 14) {
            BrandMark(size: 74)
            VStack(spacing: 6) {
                Text("好分数")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(HFTheme.text)
                Text("历次考试 · 班级 / 年段排名 · 各科成绩")
                    .font(.system(size: 12.5))
                    .foregroundStyle(HFTheme.subtext)
            }
        }
    }

    // MARK: 表单

    private var card: some View {
        VStack(alignment: .leading, spacing: 16) {
            if isMac {
                HStack(spacing: 13) {
                    BrandMark(size: 46)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("登录好分数")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(HFTheme.text)
                        Text("用你的好分数账号登录，查看自己的成绩")
                            .font(.system(size: 11.5))
                            .foregroundStyle(HFTheme.subtext)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.bottom, 2)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(isMac ? "账号" : "手机号 / 账号")
                    .font(.system(size: 11.5))
                    .foregroundStyle(HFTheme.subtext)
                TextField("", text: $name, prompt: Text("请输入手机号或账号").foregroundStyle(HFTheme.subtext.opacity(0.7)))
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .foregroundStyle(HFTheme.text)
                    .focused($focused, equals: .name)
                    .disableAutocorrection(true)
                    .hfField()
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("密码")
                    .font(.system(size: 11.5))
                    .foregroundStyle(HFTheme.subtext)
                SecureField("", text: $password, prompt: Text("请输入密码").foregroundStyle(HFTheme.subtext.opacity(0.7)))
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .foregroundStyle(HFTheme.text)
                    .focused($focused, equals: .password)
                    .onSubmit { submit() }
                    .hfField()
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("身份")
                    .font(.system(size: 11.5))
                    .foregroundStyle(HFTheme.subtext)
                HStack(spacing: 4) {
                    ForEach([2, 1], id: \.self) { value in
                        Button {
                            role = value
                        } label: {
                            Text(value == 2 ? "家长" : "学生")
                                .font(.system(size: 12.5, weight: role == value ? .semibold : .regular))
                                .foregroundStyle(role == value ? HFTheme.accent : HFTheme.subtext)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(role == value ? HFTheme.accentSoft : Color.clear)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(HFTheme.field)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

#if os(macOS)
            Toggle("记住密码", isOn: $remember)
                .toggleStyle(.checkbox)
                .font(.system(size: 12))
                .foregroundStyle(HFTheme.subtext)
#else
            Toggle("记住密码", isOn: $remember)
                .font(.system(size: 12.5))
                .foregroundStyle(HFTheme.subtext)
                .tint(HFTheme.accent)
#endif

            if let error = app.loginError, !error.isEmpty {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.system(size: 11))
                    Text(error)
                        .font(.system(size: 12))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(HFTheme.red)
            }

            Button(action: submit) {
                HStack(spacing: 8) {
                    if app.loading {
                        ProgressView()
                            .controlSize(.small)
                            .tint(isMac ? Color.black.opacity(0.8) : Color.white)
                    }
                    Text(app.loading ? "正在登录…" : "登录")
                        .font(.system(size: 14, weight: .semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .foregroundStyle(isMac ? Color.black.opacity(0.85) : Color.white)
                .background(HFTheme.accent)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(app.loading)

            VStack(alignment: .leading, spacing: 4) {
                Text("使用你自己的好分数账号登录。")
                Text("数据来自好分数官方接口，不会上传到任何第三方。")
            }
            .font(.system(size: 10.5))
            .foregroundStyle(HFTheme.subtext.opacity(0.85))

            if isMac {
                Text("第三方客户端")
                    .font(.system(size: 10))
                    .foregroundStyle(HFTheme.subtext.opacity(0.65))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 2)
            }
        }
        .hfCard(padding: 22)
    }

    private func submit() {
        focused = nil
        Task {
            await app.performLogin(loginName: name, password: password, rememberPassword: remember)
        }
    }
}
