import SwiftUI
import UniformTypeIdentifiers

/// 导出用的 CSV 文档（Excel 可直接打开，写入时加 BOM 防中文乱码）
struct CSVDocument: FileDocument {

    static var readableContentTypes: [UTType] { [.commaSeparatedText] }

    var text: String = ""

    init(text: String = "") {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        if let data = configuration.file.regularFileContents {
            text = String(data: data, encoding: .utf8) ?? ""
        }
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let bom = "\u{FEFF}"
        return FileWrapper(regularFileWithContents: Data((bom + text).utf8))
    }
}

enum Exporter {

    private static func escaped(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }

    private static func line(_ fields: [String]) -> String {
        fields.map { escaped($0) }.joined(separator: ",") + "\n"
    }

    /// 单场考试各科明细
    static func examCSV(_ exam: Exam, student: Student?) -> String {
        var text = ""
        text += line(["姓名", student?.studentName ?? ""])
        text += line(["考试", exam.name])
        text += line(["时间", Fmt.date(exam.time)])
        text += line(["总分", Fmt.score(exam.score), "满分", Fmt.score(exam.manfen)])
        text += line(["班级排名", Fmt.rank(exam.classRank), "年级排名", Fmt.rank(exam.gradeRank)])
        text += "\n"
        text += line(["科目", "得分", "满分", "得分率", "班级排名", "年级排名", "班均", "级均", "班最高", "级最高"])
        for paper in exam.sortedPapers {
            text += line([
                paper.subject,
                Fmt.score(paper.score),
                Fmt.score(paper.manfen),
                Fmt.percent(paper.rate),
                Fmt.rankShort(paper.classRank),
                Fmt.rankShort(paper.gradeRank),
                paper.classAvg == nil ? "未公布" : Fmt.score(paper.classAvg),
                paper.gradeAvg == nil ? "未公布" : Fmt.score(paper.gradeAvg),
                paper.classMax == nil ? "未公布" : Fmt.score(paper.classMax),
                paper.gradeMax == nil ? "未公布" : Fmt.score(paper.gradeMax)
            ])
        }
        return text
    }

    /// 年段排名榜
    static func rankCSV(_ result: GradeRankResult, exam: Exam) -> String {
        var text = ""
        text += line(["考试", exam.name])
        text += line(["年级人数", String(result.scored.count), "年级均分", Fmt.decimal(result.gradeAvg)])
        text += "\n"
        text += line(["名次", "姓名", "班级", "总分"])
        for row in result.scored {
            text += line([
                row.rank.map { String($0) } ?? "",
                row.name,
                row.className,
                Fmt.score(row.total)
            ])
        }
        if !result.absent.isEmpty {
            text += "\n"
            text += line(["缺考/无成绩", "姓名", "班级", ""])
            for row in result.absent {
                text += line(["", row.name, row.className, ""])
            }
        }
        return text
    }

    /// 复制到剪贴板的文字摘要
    static func summary(_ exam: Exam, student: Student?) -> String {
        var text = "【好分数】\(exam.name)\n"
        if let student {
            text += "\(student.displayName) \(student.subtitle)\n"
        }
        text += "总分 \(Fmt.score(exam.score, manfen: exam.manfen))"
        if let rate = exam.scoreRate { text += " · 得分率 \(Fmt.percent(rate))" }
        text += "\n班级排名 \(Fmt.rank(exam.classRank)) · 年级排名 \(Fmt.rank(exam.gradeRank))\n"
        text += "\n"
        for paper in exam.sortedPapers {
            text += "\(paper.subject) \(Fmt.score(paper.score, manfen: paper.manfen)) \(Fmt.percent(paper.rate))\n"
        }
        return text
    }
}
