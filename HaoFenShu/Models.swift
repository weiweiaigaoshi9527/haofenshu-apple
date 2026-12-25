import Foundation

// MARK: - 学生

struct Student: Identifiable, Hashable, Codable, Sendable {
    var studentId: String = ""
    var studentName: String = ""
    var grade: String = ""
    var className: String = ""
    var schoolName: String = ""
    var xuehao: String = ""
    var kaohao: String = ""

    var id: String { studentId.isEmpty ? studentName : studentId }

    var displayName: String { studentName.isEmpty ? "同学" : studentName }

    var subtitle: String {
        [grade, className].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    static func parse(_ d: JObj) -> Student {
        var s = Student()
        s.studentId = d.ss(["studentId", "id"])
        s.studentName = d.ss(["studentName", "name"])
        s.grade = d.s("grade")
        s.className = d.ss(["className", "banji"])
        s.schoolName = d.s("schoolName")
        s.xuehao = d.s("xuehao")
        s.kaohao = d.s("kaohao")
        return s
    }
}

// MARK: - 单科成绩

struct PaperScore: Identifiable, Hashable, Codable, Sendable {
    var subject: String = ""
    var score: Double?
    var manfen: Double?
    var scoreText: String?
    var classRank: String?
    var gradeRank: String?
    var classAvg: Double?
    var gradeAvg: Double?
    var classMax: Double?
    var gradeMax: Double?
    var pid: String = ""
    var paperId: String = ""

    var id: String { paperId + "|" + subject }

    /// 得分率 0...1
    var rate: Double? {
        guard let score, let manfen, manfen > 0 else { return nil }
        return max(0, min(1, score / manfen))
    }

    static func parse(_ d: JObj) -> PaperScore {
        var p = PaperScore()
        p.subject = d.ss(["subject", "subjectName"])
        p.score = d.dd(["score", "myScore", "realScore"])
        p.manfen = d.dd(["manfen", "fullScore"])
        p.scoreText = d.s("scoreText").isEmpty ? nil : d.s("scoreText")
        p.classRank = rankValue(d.firstValue(["classRank"]))
        p.gradeRank = rankValue(d.firstValue(["gradeRank"]))
        p.classAvg = d.shield("classAvg")
        p.gradeAvg = d.shield("gradeAvg")
        p.classMax = d.shield("classMax")
        p.gradeMax = d.shield("gradeMax")
        p.pid = d.ss(["pid", "subPaperId"])
        p.paperId = d.s("paperId")
        if p.score == nil, let t = p.scoreText { p.score = t.firstNumber }
        return p
    }

    static func rankValue(_ value: Any?) -> String? {
        if let s = value as? String {
            let t = s.trimmed
            return t.isEmpty ? nil : t
        }
        if let n = jnum(value) {
            return String(Int(n.rounded()))
        }
        return nil
    }
}

// MARK: - 考试

struct Exam: Identifiable, Hashable, Codable, Sendable {
    var examId: String = ""
    var name: String = "未命名考试"
    var time: Date?
    var typeName: String = "普通考试"
    var manfen: Double?
    var score: Double?
    var scoreText: String?
    var classRank: String?
    var gradeRank: String?
    var classStuNum: Int?
    var gradeStuNum: Int?
    var classAvg: Double?
    var gradeAvg: Double?
    var classMax: Double?
    var gradeMax: Double?
    var papers: [PaperScore] = []

    var id: String { examId }

    /// 只公布了一两科时视为“部分科目已发布”
    var isPartial: Bool { !papers.isEmpty && papers.count <= 2 }

    var scoreRate: Double? {
        guard let score, let manfen, manfen > 0 else { return nil }
        return max(0, min(1, score / manfen))
    }

    var sortedPapers: [PaperScore] {
        papers.sorted { a, b in
            let ia = Exam.subjectOrder.firstIndex(of: a.subject) ?? 99
            let ib = Exam.subjectOrder.firstIndex(of: b.subject) ?? 99
            if ia == ib { return a.subject < b.subject }
            return ia < ib
        }
    }

    static let subjectOrder = ["语文", "数学", "英语", "物理", "化学", "生物", "政治", "道德与法治", "历史", "地理"]

    static func subjectIndex(_ subject: String) -> Int {
        subjectOrder.firstIndex(of: subject) ?? 99
    }

    static func parse(_ d: JObj, fallbackId: String = "") -> Exam {
        var e = Exam()
        let eid = d.ss(["examId", "id"])
        e.examId = eid.isEmpty ? fallbackId : eid
        let name = d.ss(["name", "examName"])
        e.name = name.isEmpty ? "未命名考试" : name
        e.time = parseTime(d.firstValue(["time", "examTime", "createTime"]))
        let type = d.ss(["typeName", "examTypeName"])
        e.typeName = type.isEmpty ? "普通考试" : type
        e.score = d.dd(["score", "total", "totalScore"])
        e.manfen = d.dd(["manfen", "fullScore", "totalManfen"])
        e.scoreText = d.s("scoreText").isEmpty ? nil : d.s("scoreText")
        e.classRank = PaperScore.rankValue(d.firstValue(["classRank"]))
        e.gradeRank = PaperScore.rankValue(d.firstValue(["gradeRank"]))
        e.classStuNum = d.i("classStuNum")
        e.gradeStuNum = d.i("gradeStuNum")
        e.classAvg = d.shield("classAvg")
        e.gradeAvg = d.shield("gradeAvg")
        e.classMax = d.shield("classMax")
        e.gradeMax = d.shield("gradeMax")
        e.papers = d.a("papers")
            .map { PaperScore.parse(jdict($0)) }
            .filter { !$0.subject.isEmpty }

        if e.score == nil, let t = e.scoreText { e.score = t.firstNumber }

        // 官方顶层满分偶尔被放大（如 950 -> 14250），按各科满分之和归一
        let sumManfen = e.papers.reduce(0) { $0 + ($1.manfen ?? 0) }
        if sumManfen > 0 {
            if let manfen = e.manfen, manfen > sumManfen * 1.05 {
                e.manfen = sumManfen
            } else if e.manfen == nil {
                e.manfen = sumManfen
            }
        }

        e.papers.sort { a, b in
            let ia = subjectIndex(a.subject)
            let ib = subjectIndex(b.subject)
            if ia == ib { return a.subject < b.subject }
            return ia < ib
        }
        return e
    }

    static func parseTime(_ value: Any?) -> Date? {
        if let n = jnum(value), n > 0 {
            let seconds = n > 1_000_000_000_000 ? n / 1000 : n
            return Date(timeIntervalSince1970: seconds)
        }
        if let s = value as? String {
            let t = s.trimmed
            guard !t.isEmpty else { return nil }
            let formats = ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd"]
            for format in formats {
                let f = DateFormatter()
                f.locale = Locale(identifier: "zh_CN")
                f.timeZone = TimeZone(identifier: "Asia/Shanghai")
                f.dateFormat = format
                if let d = f.date(from: t) { return d }
            }
        }
        return nil
    }
}

// MARK: - 年段排名

struct RankRow: Identifiable, Hashable, Codable, Sendable {
    var studentId: String = ""
    var name: String = ""
    var className: String = ""
    var total: Double?
    var papers: [PaperScore] = []
    var absent: Bool = false
    var isMe: Bool = false
    var rank: Int?

    var id: String { studentId.isEmpty ? name + className : studentId }

    func paper(_ subject: String) -> PaperScore? {
        papers.first { $0.subject == subject }
    }
}

struct ClassStat: Identifiable, Hashable, Codable, Sendable {
    var className: String = ""
    var count: Int = 0
    var avg: Double = 0
    var maxScore: Double = 0
    var minScore: Double = 0
    var median: Double = 0
    var rank: Int = 0

    var id: String { className + "|" + String(rank) }
}

struct GradeRankResult: Hashable, Codable, Sendable {
    var rows: [RankRow] = []
    var scored: [RankRow] = []
    var absent: [RankRow] = []
    var myRow: RankRow?
    var gradeAvg: Double = 0
    var gradeMax: Double = 0
    var gradeMin: Double = 0
    var classStats: [ClassStat] = []

    static func build(rows: [RankRow]) -> GradeRankResult {
        var result = GradeRankResult()
        result.rows = rows
        var scored = rows.filter { !$0.absent && ($0.total ?? 0) > 0 }
            .sorted { ($0.total ?? 0) > ($1.total ?? 0) }

        var lastScore: Double?
        var lastRank = 0
        for index in scored.indices {
            let score = scored[index].total ?? 0
            if let previous = lastScore, abs(previous - score) < 0.0001 {
                scored[index].rank = lastRank
            } else {
                lastRank = index + 1
                scored[index].rank = lastRank
                lastScore = score
            }
        }

        result.scored = scored
        result.absent = rows.filter { $0.absent || ($0.total ?? 0) <= 0 }

        // 把名次写回全量 rows，便于总榜展示
        var rankMap: [String: Int] = [:]
        for row in scored {
            if let rank = row.rank { rankMap[row.id] = rank }
        }
        result.rows = rows.map { row in
            var copy = row
            copy.rank = rankMap[row.id]
            return copy
        }

        result.myRow = rows.first { $0.isMe }
        if let mine = result.myRow, let rank = rankMap[mine.id] {
            result.myRow?.rank = rank
        }

        let totals = scored.compactMap { $0.total }
        if let max = totals.max(), let min = totals.min(), !totals.isEmpty {
            result.gradeMax = max
            result.gradeMin = min
            result.gradeAvg = (totals.reduce(0, +) / Double(totals.count) * 10).rounded() / 10
        }

        // 班级均分榜
        var byClass: [String: [Double]] = [:]
        for row in scored {
            guard let total = row.total else { continue }
            byClass[row.className, default: []].append(total)
        }
        let stats: [ClassStat] = byClass.map { name, scores in
            let sorted = scores.sorted(by: >)
            let sum = sorted.reduce(0, +)
            let median: Double
            if sorted.count % 2 == 0 && sorted.count >= 2 {
                median = (sorted[sorted.count / 2 - 1] + sorted[sorted.count / 2]) / 2
            } else {
                median = sorted[sorted.count / 2]
            }
            return ClassStat(
                className: name,
                count: sorted.count,
                avg: (sum / Double(sorted.count) * 10).rounded() / 10,
                maxScore: sorted.first ?? 0,
                minScore: sorted.last ?? 0,
                median: (median * 10).rounded() / 10,
                rank: 0
            )
        }
        .sorted { $0.avg > $1.avg }
        .enumerated()
        .map { index, stat in
            var copy = stat
            copy.rank = index + 1
            return copy
        }
        result.classStats = stats
        return result
    }
}

// MARK: - 单科排名

struct SubjectRankResult: Hashable, Codable, Sendable {
    var subject: String = ""
    var rows: [RankRow] = []
    var myRank: Int?
    var myClassRank: Int?
    var classTotal: Int = 0
    var gradeTotal: Int = 0
    var avg: Double = 0
    var maxScore: Double = 0
    var minScore: Double = 0
    var classStats: [ClassStat] = []

    static func build(rows: [RankRow], subject: String, myClass: String, myId: String) -> SubjectRankResult {
        var result = SubjectRankResult(subject: subject)
        var list: [RankRow] = []
        for row in rows {
            guard let paper = row.paper(subject), let score = paper.score, score > 0 else { continue }
            var copy = RankRow(
                studentId: row.studentId,
                name: row.name,
                className: row.className,
                total: score,
                papers: [],
                absent: false,
                isMe: row.isMe || row.studentId == myId,
                rank: nil
            )
            copy.papers = [paper]
            list.append(copy)
        }
        list.sort { ($0.total ?? 0) > ($1.total ?? 0) }
        var lastScore: Double?
        var lastRank = 0
        for index in list.indices {
            let score = list[index].total ?? 0
            if let previous = lastScore, abs(previous - score) < 0.0001 {
                list[index].rank = lastRank
            } else {
                lastRank = index + 1
                list[index].rank = lastRank
                lastScore = score
            }
        }
        result.rows = list
        result.gradeTotal = list.count
        let mine = list.first { $0.isMe }
        result.myRank = mine?.rank
        let classRows = list.filter { $0.className == myClass }
        result.classTotal = classRows.count
        if let mine, let score = mine.total {
            result.myClassRank = classRows.filter { ($0.total ?? 0) > score }.count + 1
        }
        let scores = list.compactMap { $0.total }
        if let max = scores.max(), let min = scores.min(), !scores.isEmpty {
            result.maxScore = max
            result.minScore = min
            result.avg = (scores.reduce(0, +) / Double(scores.count) * 10).rounded() / 10
        }
        var byClass: [String: [Double]] = [:]
        for row in list {
            guard let score = row.total else { continue }
            byClass[row.className, default: []].append(score)
        }
        result.classStats = byClass.map { name, scores in
            let sorted = scores.sorted(by: >)
            let avg = sorted.reduce(0, +) / Double(sorted.count)
            return ClassStat(
                className: name,
                count: sorted.count,
                avg: (avg * 10).rounded() / 10,
                maxScore: sorted.first ?? 0,
                minScore: sorted.last ?? 0,
                median: (avg * 10).rounded() / 10,
                rank: 0
            )
        }
        .sorted { $0.avg > $1.avg }
        .enumerated()
        .map { index, stat in
            var copy = stat
            copy.rank = index + 1
            return copy
        }
        return result
    }
}

// MARK: - 答题卡

struct AnswerQuestion: Identifiable, Hashable, Codable, Sendable {
    var id: String = ""
    var name: String = ""
    var manfen: Double = 0
    var score: Double = 0
    var myAnswer: String = ""
    var answer: String = ""
    var type: Int = 1
    var urls: [String] = []
}

struct AnswerSheet: Hashable, Codable, Sendable {
    var pages: [String] = []
    var paperPics: [String] = []
    var questions: [AnswerQuestion] = []

    var rate: Double? {
        let total = questions.reduce(0) { $0 + $1.manfen }
        let got = questions.reduce(0) { $0 + $1.score }
        guard total > 0 else { return nil }
        return max(0, min(1, got / total))
    }

    static func parse(_ d: JObj) -> AnswerSheet {
        var sheet = AnswerSheet()
        sheet.pages = d.a("url").compactMap { $0 as? String }
        if sheet.pages.isEmpty {
            sheet.pages = d.a("pictures").compactMap { $0 as? String }
        }
        sheet.paperPics = d.a("paperPic").compactMap { $0 as? String }
        sheet.questions = d.a("questions").map { item in
            let q = jdict(item)
            var question = AnswerQuestion()
            question.id = q.s("id")
            question.name = q.ss(["name", "questionName", "order", "no"])
            question.manfen = q.d("manfen") ?? 0
            question.score = q.d("score") ?? q.s("scoreS").firstNumber ?? 0
            question.myAnswer = q.ss(["myAnswer", "my_answer"])
            question.answer = q.s("answer")
            question.type = q.i("type") ?? 1
            question.urls = q.a("url").compactMap { $0 as? String }
            if question.name.isEmpty { question.name = "题目" }
            return question
        }
        for index in sheet.questions.indices where sheet.questions[index].id.isEmpty {
            sheet.questions[index].id = "q\(index)"
        }
        return sheet
    }
}

// MARK: - 错题

struct WrongSubject: Identifiable, Hashable, Codable, Sendable {
    var subject: String = ""
    var noReview: Int = 0
    var total: Int = 0

    var id: String { subject }
}

struct WrongItem: Identifiable, Hashable, Codable, Sendable {
    var id: String = ""
    var name: String = ""
    var myScore: Double?
    var manfen: Double?
    var myAnswer: String = ""
    var answer: String = ""
    var knowledges: [String] = []
}

// MARK: - 击败率

struct DefeatSubject: Identifiable, Hashable, Codable, Sendable {
    var subject: String = ""
    var gradeDefeat: Double?
    var classDefeat: Double?

    var id: String { subject }
}

// MARK: - 分数段分布

struct DistLevel: Identifiable, Hashable, Codable, Sendable {
    var minScore: Double = 0
    var maxScore: Double = 0
    var classCount: Int = 0
    var gradeCount: Int = 0

    var id: String { "\(minScore)-\(maxScore)" }
}

struct Distribution: Hashable, Codable, Sendable {
    var levels: [DistLevel] = []
    var myScore: Double?
    var beat: Double?
    var count: Int = 0

    var totalGradeCount: Int {
        levels.reduce(0) { $0 + $1.gradeCount }
    }

    static func parse(_ d: JObj) -> Distribution {
        var dist = Distribution()
        dist.myScore = d.d("myScore")
        dist.beat = d.d("beat")
        dist.count = d.i("count") ?? 0
        var raw = d.a("levels")
        if raw.isEmpty { raw = d.a("groups") }
        dist.levels = raw.map { item in
            let o = jdict(item)
            return DistLevel(
                minScore: o.d("min") ?? 0,
                maxScore: o.d("max") ?? 0,
                classCount: o.i("classStuNum") ?? o.i("classCount") ?? 0,
                gradeCount: o.i("gradeStuNum") ?? o.i("gradeCount") ?? 0
            )
        }
        .sorted { $0.minScore < $1.minScore }
        return dist
    }

    /// 用分数段人数估算名次区间
    func estimate(myScore: Double, gradeTotal: Int) -> (low: Int, high: Int, total: Int)? {
        guard !levels.isEmpty else { return nil }
        // 比我所在的段高一档的分数段人数之和
        var above = 0
        var ownCount = 0
        for level in levels where level.minScore > myScore {
            above += level.gradeCount
        }
        for level in levels where myScore >= level.minScore && myScore <= level.maxScore {
            ownCount = level.gradeCount
        }
        let total = gradeTotal > 0 ? gradeTotal : totalGradeCount
        guard total > 0 else { return nil }
        let low = above + 1
        let high = max(low, above + max(ownCount, 1))
        return (low: min(low, total), high: min(high, total), total: total)
    }
}

// MARK: - 趋势

struct TrendPoint: Identifiable, Hashable, Codable, Sendable {
    var id: String = ""
    var name: String = ""
    var date: Date = Date(timeIntervalSince1970: 0)
    var score: Double = 0
    var manfen: Double = 0
    var rank: Int?

    var rate: Double? {
        guard manfen > 0 else { return nil }
        return max(0, min(1, score / manfen))
    }
}

struct SubjectTrend: Identifiable, Hashable, Codable, Sendable {
    var subject: String = ""
    var points: [TrendPoint] = []

    var id: String { subject }

    var latest: Double? { points.last?.score }

    var diff: Double? {
        guard points.count >= 2 else { return nil }
        return points[points.count - 1].score - points[points.count - 2].score
    }
}

// MARK: - 分析建议

struct Advice: Identifiable, Hashable, Sendable {
    enum Tone: String, Sendable {
        case good, warn, info
    }

    var id: String = UUID().uuidString
    var icon: String = "lightbulb"
    var title: String = ""
    var detail: String = ""
    var tone: Tone = .info

    static func build(exam: Exam, user: Student?) -> [Advice] {
        var list: [Advice] = []
        let name = user?.displayName ?? "你"

        if let rate = exam.scoreRate {
            let percent = Int((rate * 100).rounded())
            let detail: String
            switch percent {
            case 90...: detail = "总分得分率 \(percent)%，整体掌握很扎实，保持节奏即可。"
            case 80..<90: detail = "总分得分率 \(percent)%，基础较稳，重点补 1–2 门短板就能再上一个台阶。"
            case 70..<80: detail = "总分得分率 \(percent)%，中档题还有明显丢分，建议先抓课本例题和错题重做。"
            default: detail = "总分得分率 \(percent)%，基础题失分偏多，优先把每科的基础题全部拿稳。"
            }
            list.append(Advice(icon: "gauge.medium", title: "总体表现", detail: detail, tone: percent >= 80 ? .good : .warn))
        }

        let papers = exam.sortedPapers.filter { $0.rate != nil }
        if let best = papers.max(by: { ($0.rate ?? 0) < ($1.rate ?? 0) }) {
            list.append(Advice(
                icon: "star.fill",
                title: "优势科目 · \(best.subject)",
                detail: "\(name)在\(best.subject)拿到 \(Fmt.score(best.score, manfen: best.manfen))，得分率 \(Fmt.percent(best.rate))，可以保持现有练习强度，把时间更多让给弱科。",
                tone: .good
            ))
        }
        if let worst = papers.min(by: { ($0.rate ?? 0) < ($1.rate ?? 0) }) {
            list.append(Advice(
                icon: "exclamationmark.triangle.fill",
                title: "待提升科目 · \(worst.subject)",
                detail: "\(worst.subject)得分率 \(Fmt.percent(worst.rate))，是本场最薄弱的一科。建议先整理这场考试的错题，再做同类型题 10–15 道巩固。",
                tone: .warn
            ))
        }

        let belowAvg = papers.filter { paper in
            guard let score = paper.score, let avg = paper.classAvg else { return false }
            return score < avg
        }
        if !belowAvg.isEmpty {
            let names = belowAvg.map { $0.subject }.joined(separator: "、")
            list.append(Advice(
                icon: "person.2.fill",
                title: "低于班均",
                detail: "\(names)低于班级平均分，课堂上跟紧这几位老师的讲评，优先把这几科作业里的错题吃透。",
                tone: .warn
            ))
        } else if papers.contains(where: { $0.classAvg != nil }) {
            list.append(Advice(
                icon: "person.2.fill",
                title: "班级对比",
                detail: "已公布班均的科目里，你的分数都不低于班均，说明基础环节没问题，下一步可以冲年级前列。",
                tone: .good
            ))
        }

        if let gradeRank = exam.gradeRank, Int(gradeRank) != nil {
            list.append(Advice(
                icon: "list.number",
                title: "年级位置",
                detail: "本场年级排名 \(Fmt.rank(gradeRank))，可结合「全校排名」查看与年级前列的分差。",
                tone: .info
            ))
        } else {
            list.append(Advice(
                icon: "eye.slash.fill",
                title: "排名被屏蔽",
                detail: "学校隐藏了本场数字排名。可到「全校排名」抓取全年级成绩，用公开数据估算自己的位置。",
                tone: .info
            ))
        }

        return list
    }
}
