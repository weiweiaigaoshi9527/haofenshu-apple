import SwiftUI

// MARK: - 通用卡片

struct SectionCard<Content: View>: View {

    let title: String
    let subtitle: String?
    let content: () -> Content

    init(_ title: String, subtitle: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(HFTheme.text)
                Spacer(minLength: 8)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 11.5))
                        .foregroundStyle(HFTheme.subtext)
                        .lineLimit(1)
                }
            }
            content()
        }
        .hfCard(padding: 16)
    }
}

struct StatCard: View {

    var title: String
    var value: String
    var unit: String?
    var sub: String?
    var tint: Color = HFTheme.text
    var footer: AnyView?

    init(title: String, value: String, unit: String? = nil, sub: String? = nil, tint: Color = HFTheme.text) {
        self.title = title
        self.value = value
        self.unit = unit
        self.sub = sub
        self.tint = tint
        self.footer = nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 11.5))
                .foregroundStyle(HFTheme.subtext)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let unit, !unit.isEmpty {
                    Text("/" + unit)
                        .font(.system(size: 11.5))
                        .foregroundStyle(HFTheme.subtext)
                }
            }
            if let sub, !sub.isEmpty {
                Text(sub)
                    .font(.system(size: 11))
                    .foregroundStyle(HFTheme.subtext)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let footer { footer }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hfCard(padding: 14)
    }
}

// MARK: - 进度条

struct RateBar: View {

    var rate: Double?
    var tint: Color = HFTheme.accent
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(HFTheme.stroke)
                Capsule()
                    .fill(tint)
                    .frame(width: geometry.size.width * max(0, min(1, rate ?? 0)))
            }
        }
        .frame(height: height)
    }
}

// MARK: - 排名小方块

struct RankBox: View {

    var label: String
    var value: String
    var tint: Color = HFTheme.text

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Text(label)
                .font(.system(size: 10.5))
                .foregroundStyle(HFTheme.subtext)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .padding(.horizontal, 4)
        .background(HFTheme.cardAlt)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

// MARK: - 标签

struct TagPill: View {

    var text: String
    var color: Color = HFTheme.accent

    var body: some View {
        Text(text)
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.12))
            .clipShape(Capsule())
    }
}

// MARK: - 科目选择条

struct SubjectChips: View {

    var items: [String]
    var selection: String
    var onSelect: (String) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items, id: \.self) { item in
                    Button {
                        onSelect(item)
                    } label: {
                        Text(item)
                            .font(.system(size: 12.5, weight: item == selection ? .semibold : .regular))
                            .foregroundStyle(item == selection ? HFTheme.accent : HFTheme.subtext)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(item == selection ? HFTheme.accentSoft : HFTheme.cardAlt)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule().stroke(item == selection ? HFTheme.accent.opacity(0.45) : Color.clear, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
    }
}

// MARK: - 迷你趋势柱

struct MiniBars: View {

    var rates: [Double]
    var tint: Color = HFTheme.accent

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            if rates.isEmpty {
                Text("暂无走势")
                    .font(.system(size: 11))
                    .foregroundStyle(HFTheme.subtext)
            } else {
                ForEach(rates.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(tint.opacity(0.9))
                        .frame(width: 7, height: max(4, 26 * CGFloat(max(0, min(1, rates[index])))))
                }
            }
        }
        .frame(height: 26, alignment: .bottomLeading)
    }
}

// MARK: - 空状态 / 加载

struct EmptyHint: View {

    var icon: String
    var title: String
    var message: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 26))
                .foregroundStyle(HFTheme.subtext.opacity(0.75))
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(HFTheme.text)
            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(HFTheme.subtext)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 16)
    }
}

struct LoadingHint: View {

    var text: String = "正在加载…"

    var body: some View {
        HStack(spacing: 9) {
            ProgressView()
                .controlSize(.small)
                .tint(HFTheme.accent)
            Text(text)
                .font(.system(size: 12.5))
                .foregroundStyle(HFTheme.subtext)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
    }
}

// MARK: - 学员头像

struct AvatarView: View {

    var name: String
    var size: CGFloat = 38

    private var initial: String {
        String(name.prefix(1))
    }

    var body: some View {
        Text(initial)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(HFTheme.accent)
            .frame(width: size, height: size)
            .background(HFTheme.accentSoft)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.32, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.32, style: .continuous)
                    .stroke(HFTheme.accent.opacity(0.25), lineWidth: 1)
            )
    }
}

// MARK: - 数据小行

struct MetricRow: View {

    var title: String
    var value: String
    var tint: Color = HFTheme.text

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 12.5))
                .foregroundStyle(HFTheme.subtext)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(tint)
                .monospacedDigit()
        }
    }
}
