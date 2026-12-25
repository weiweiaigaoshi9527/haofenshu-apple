import Foundation

/// 本地存档：考试列表 + 打开过的考试详情，断网也能看
enum ArchiveStore {

    private static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = base.appendingPathComponent("HaoFenShu", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private static var listFile: URL { folder.appendingPathComponent("archive-exams.json") }
    private static var detailFile: URL { folder.appendingPathComponent("archive-details.json") }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        return encoder
    }()

    static func loadExams() -> [Exam] {
        guard let data = try? Data(contentsOf: listFile) else { return [] }
        return (try? JSONDecoder().decode([Exam].self, from: data)) ?? []
    }

    static func saveExams(_ exams: [Exam]) {
        guard let data = try? encoder.encode(exams) else { return }
        try? data.write(to: listFile, options: .atomic)
    }

    private static func loadDetails() -> [String: Exam] {
        guard let data = try? Data(contentsOf: detailFile) else { return [:] }
        return (try? JSONDecoder().decode([String: Exam].self, from: data)) ?? [:]
    }

    private static func saveDetails(_ details: [String: Exam]) {
        guard let data = try? encoder.encode(details) else { return }
        try? data.write(to: detailFile, options: .atomic)
    }

    static func loadDetail(_ examId: String) -> Exam? {
        loadDetails()[examId]
    }

    static func saveDetail(_ exam: Exam) {
        guard !exam.examId.isEmpty else { return }
        var details = loadDetails()
        details[exam.examId] = exam
        // 只保留最近 60 场，避免存档无限膨胀
        if details.count > 60 {
            let sorted = details.values.sorted { ($0.time ?? .distantPast) > ($1.time ?? .distantPast) }
            var trimmed: [String: Exam] = [:]
            for item in sorted.prefix(60) { trimmed[item.examId] = item }
            details = trimmed
        }
        saveDetails(details)
    }

    static func clear() {
        try? FileManager.default.removeItem(at: listFile)
        try? FileManager.default.removeItem(at: detailFile)
    }

    static func sizeText() -> String {
        let fm = FileManager.default
        var total = 0
        for url in [listFile, detailFile] {
            if let attrs = try? fm.attributesOfItem(atPath: url.path),
               let size = attrs[.size] as? Int {
                total += size
            }
        }
        if total < 1024 { return "\(total) B" }
        return String(format: "%.0f KB", Double(total) / 1024)
    }
}
