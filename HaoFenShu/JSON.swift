import Foundation

/// 接口返回的 JSON 对象（JSONSerialization 的结果）
typealias JObj = [String: Any]

func jdict(_ value: Any?) -> JObj {
    if let d = value as? JObj { return d }
    if let d = value as? NSDictionary {
        var out: JObj = [:]
        for (k, v) in d {
            if let key = k as? String { out[key] = v }
        }
        return out
    }
    return [:]
}

func jarr(_ value: Any?) -> [Any] {
    if let a = value as? [Any] { return a }
    if let a = value as? NSArray { return a.map { $0 } }
    return []
}

/// 数字字段：兼容 Int / Double / NSNumber / "123" / "88%" / "1,234"
func jnum(_ value: Any?) -> Double? {
    guard let value else { return nil }
    switch value {
    case let d as Double:
        return d.isFinite ? d : nil
    case let i as Int:
        return Double(i)
    case let n as NSNumber:
        return n.doubleValue
    case let s as String:
        let t = s
            .replacingOccurrences(of: "%", with: "")
            .replacingOccurrences(of: ",", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty || t.contains("*") { return nil }
        return Double(t)
    default:
        return nil
    }
}

/// 官方把不公布的分数、均分返回成 "**" 或 "屏蔽"
func shieldNum(_ value: Any?) -> Double? {
    if let s = value as? String, s.contains("*") || s.contains("屏蔽") { return nil }
    return jnum(value)
}

func textOf(_ value: Any?) -> String {
    if let s = value as? String { return s }
    if let n = value as? NSNumber { return n.stringValue }
    return ""
}

extension Dictionary where Key == String, Value == Any {

    func s(_ key: String) -> String {
        textOf(self[key]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func d(_ key: String) -> Double? {
        jnum(self[key])
    }

    func shield(_ key: String) -> Double? {
        shieldNum(self[key])
    }

    func i(_ key: String) -> Int? {
        guard let d = jnum(self[key]) else { return nil }
        return Int(d.rounded())
    }

    func a(_ key: String) -> [Any] {
        jarr(self[key])
    }

    func o(_ key: String) -> JObj {
        jdict(self[key])
    }

    func b(_ key: String) -> Bool {
        if let v = self[key] as? Bool { return v }
        if let n = jnum(self[key]) { return n != 0 }
        return false
    }

    /// 依次尝试多个字段名，返回第一个非空字符串
    func ss(_ keys: [String]) -> String {
        for key in keys {
            let v = s(key)
            if !v.isEmpty { return v }
        }
        return ""
    }

    /// 依次尝试多个字段名，返回第一个可解析数字
    func dd(_ keys: [String]) -> Double? {
        for key in keys {
            if let v = d(key) { return v }
        }
        return nil
    }

    func firstValue(_ keys: [String]) -> Any? {
        for key in keys {
            if let v = self[key] { return v }
        }
        return nil
    }
}

extension Array {
    func chunked(_ size: Int) -> [[Element]] {
        guard size > 0, !isEmpty else { return [self] }
        return stride(from: 0, to: count, by: size).map {
            Array(self[$0 ..< Swift.min($0 + size, count)])
        }
    }
}

extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 取字符串里第一个数字，例如 "129.5/150" -> 129.5
    var firstNumber: Double? {
        guard let range = range(of: "\\d+(?:\\.\\d+)?", options: .regularExpression) else {
            return nil
        }
        return Double(self[range])
    }

    /// 粗略去掉 HTML 标签，用于题干/解析
    var strippedHTML: String {
        replacingOccurrences(of: "<br>", with: "\n")
            .replacingOccurrences(of: "<br/>", with: "\n")
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
