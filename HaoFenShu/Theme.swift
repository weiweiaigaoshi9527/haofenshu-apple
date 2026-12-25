import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

// MARK: - 颜色与样式
//
// Mac 版沿用桌面端的深色 + 金色主题；iPhone 版沿用移动端的浅色 + 橙色主题，
// 两端共用同一套语义色，视图只引用语义色即可。

enum HFTheme {

#if os(macOS)
    static let bg = Color(hex: 0x0E1014)
    static let sidebar = Color(hex: 0x0A0C0F)
    static let card = Color(hex: 0x171A20)
    static let cardAlt = Color(hex: 0x1E222A)
    static let stroke = Color.white.opacity(0.07)
    static let text = Color(hex: 0xF3F4F6)
    static let subtext = Color(hex: 0x8C929C)
    static let accent = Color(hex: 0xE9B949)
    static let accentSoft = Color(hex: 0xE9B949).opacity(0.14)
    static let green = Color(hex: 0x3AC27C)
    static let red = Color(hex: 0xE5645C)
    static let field = Color(hex: 0x1B1F26)
#else
    static let bg = Color(hex: 0xF5F6F8)
    static let sidebar = Color.white
    static let card = Color.white
    static let cardAlt = Color(hex: 0xF7F8FA)
    static let stroke = Color(hex: 0xE8EAEE)
    static let text = Color(hex: 0x17181A)
    static let subtext = Color(hex: 0x7C828C)
    static let accent = Color(hex: 0xF5A623)
    static let accentSoft = Color(hex: 0xF5A623).opacity(0.12)
    static let green = Color(hex: 0x1FA463)
    static let red = Color(hex: 0xD9534F)
    static let field = Color(hex: 0xF2F3F6)
#endif

    static let corner: CGFloat = 16
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}

// MARK: - 卡片背景

struct HFCardBackground: ViewModifier {
    var padding: CGFloat = 16
    var radius: CGFloat = HFTheme.corner
    var fill: Color = HFTheme.card

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(HFTheme.stroke, lineWidth: 1)
            )
    }
}

extension View {
    func hfCard(padding: CGFloat = 16, radius: CGFloat = HFTheme.corner, fill: Color = HFTheme.card) -> some View {
        modifier(HFCardBackground(padding: padding, radius: radius, fill: fill))
    }

    func hfField() -> some View {
        self
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(HFTheme.field)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(HFTheme.stroke, lineWidth: 1)
            )
    }
}

// MARK: - 文案格式

enum Fmt {

    static func score(_ value: Double?) -> String {
        guard let value else { return "—" }
        if abs(value.rounded() - value) < 0.001 {
            return String(Int(value.rounded()))
        }
        return String(format: "%.1f", value)
    }

    static func score(_ value: Double?, manfen: Double?) -> String {
        let s = score(value)
        guard let manfen, manfen > 0 else { return s }
        return s + "/" + score(manfen)
    }

    /// 0...1 的得分率
    static func percent(_ rate: Double?) -> String {
        guard let rate, rate.isFinite else { return "—" }
        return "\(Int((rate * 100).rounded()))%"
    }

    /// 官方返回的排名可能是数字、"B 等"、"屏蔽"、"**"、"未公布"
    static func rank(_ raw: String?) -> String {
        guard var s = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty else {
            return "未公布"
        }
        if s.contains("*") || s.contains("屏蔽") { return "屏蔽" }
        if s.hasSuffix("等") { return s }
        if let n = Int(s) { return "第 \(n) 名" }
        s = s.replacingOccurrences(of: "名", with: "")
        if let n = Int(s) { return "第 \(n) 名" }
        return s
    }

    static func rankShort(_ raw: String?) -> String {
        guard let s = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty else {
            return "未公布"
        }
        if s.contains("*") || s.contains("屏蔽") { return "屏蔽" }
        if s.hasSuffix("等") { return s }
        if let n = Int(s) { return "\(n)" }
        return s
    }

    static func date(_ date: Date?) -> String {
        guard let date else { return "时间未知" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月d日"
        return f.string(from: date)
    }

    static func dateShort(_ date: Date?) -> String {
        guard let date else { return "—" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy.MM.dd"
        return f.string(from: date)
    }

    static func monthDay(_ date: Date?) -> (month: String, day: String) {
        guard let date else { return ("--", "--") }
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "MM"
        let m = f.string(from: date)
        f.dateFormat = "dd"
        let d = f.string(from: date)
        return (month: m, day: d)
    }

    static func decimal(_ value: Double?, digits: Int = 1) -> String {
        guard let value, value.isFinite else { return "—" }
        return String(format: "%.\(digits)f", value)
    }
}

// MARK: - 简易提示

enum Platform {
    static func copy(_ text: String) {
#if os(macOS)
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
#else
        UIPasteboard.general.string = text
#endif
    }
}
