import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// MARK: - 错误

struct ApiError: LocalizedError, Sendable {
    let code: Int
    let message: String

    var errorDescription: String? { message }

    var isAuthExpired: Bool { code == 3001 || code == 3002 || code == 401 }
}

// MARK: - 好分数官方接口客户端
//
// 与网页版 / 安卓原生版保持一致：
//   - 域名 https://hfs-be.yunxiao.com
//   - 登录 POST /v2/users/sessions  {loginName, password, roleType, rememberMe}
//   - 鉴权请求头 hfs-token
//   - 响应 {code, msg, data}，code == 0 视为成功

final class HfsAPI: @unchecked Sendable {

    static let base = "https://hfs-be.yunxiao.com"

    private let session: URLSession
    private let lock = NSLock()
    private var tokenStorage = ""

    var token: String {
        lock.lock(); defer { lock.unlock() }
        return tokenStorage
    }

    func setToken(_ token: String) {
        lock.lock(); tokenStorage = token; lock.unlock()
    }

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 45
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.httpAdditionalHeaders = [
            "Accept": "application/json",
            "Origin": "https://mobile.haofenshu.com",
            "Referer": "https://mobile.haofenshu.com/",
            "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
            "Accept-Language": "zh-CN,zh;q=0.9"
        ]
        session = URLSession(configuration: config)
    }

    // MARK: 基础请求

    func request(
        _ path: String,
        method: String = "GET",
        query: [String: String?] = [:],
        body: JObj? = nil
    ) async throws -> Any {

        guard var components = URLComponents(string: HfsAPI.base + path) else {
            throw ApiError(code: -1, message: "接口地址不合法")
        }
        let items = query.compactMap { key, value -> URLQueryItem? in
            guard let value, !value.isEmpty else { return nil }
            return URLQueryItem(name: key, value: value)
        }
        if !items.isEmpty { components.queryItems = items }
        guard let url = components.url else {
            throw ApiError(code: -1, message: "接口地址不合法")
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let current = token
        if !current.isEmpty {
            request.setValue(current, forHTTPHeaderField: "hfs-token")
        }
        if let body {
            request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
            request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            if error.code == .cancelled { throw error }
            throw ApiError(code: -100, message: "网络连接失败，请检查网络后重试")
        }
        guard let http = response as? HTTPURLResponse else {
            throw ApiError(code: -2, message: "服务器没有返回有效响应")
        }
        guard !data.isEmpty else {
            throw ApiError(code: -2, message: "服务器返回空响应（HTTP \(http.statusCode)）")
        }
        guard let root = try? JSONSerialization.jsonObject(with: data) as? JObj else {
            throw ApiError(code: -3, message: "响应解析失败（HTTP \(http.statusCode)）")
        }

        let code = root.i("code") ?? -1
        var message = root.s("msg")
        if message.isEmpty { message = root.s("message") }
        if code != 0 {
            if message.isEmpty { message = "请求失败（\(code)）" }
            throw ApiError(code: code, message: message)
        }
        return root["data"] ?? NSNull()
    }

    // MARK: 登录 / 用户

    func login(loginName: String, password: String, roleType: Int) async throws -> String {
        let data = try await request(
            "/v2/users/sessions",
            method: "POST",
            body: [
                "loginName": loginName.trimmed,
                "password": password,
                "roleType": roleType,
                "rememberMe": 1
            ]
        )
        let dict = jdict(data)
        let token = dict.ss(["token", "hfsToken"])
        guard !token.isEmpty else {
            throw ApiError(code: -4, message: "登录失败：服务器未返回登录凭证")
        }
        setToken(token)
        return token
    }

    func snapshot() async throws -> Student {
        var student = Student()

        if let data = try? await request("/v2/user-center/user-snapshot") {
            let dict = jdict(data)
            student = Student.parse(dict.o("student"))
            if student.studentId.isEmpty, let first = dict.a("students").first {
                student = Student.parse(jdict(first))
            }
        }

        if student.studentId.isEmpty, let data = try? await request("/v2/user-center/profile") {
            let profile = jdict(data)
            student = Student.parse(profile.o("student"))
            if student.studentId.isEmpty {
                student = Student.parse(profile)
            }
        }

        if student.studentId.isEmpty, let first = try? await relatedStudents(), let child = first.first {
            student = child
        }

        guard !student.studentId.isEmpty else {
            throw ApiError(code: -6, message: "没有读取到账号绑定的学生信息")
        }
        return student
    }

    func relatedStudents() async throws -> [Student] {
        let data = try await request("/v2/user-center/related-students")
        var array = jarr(data)
        if array.isEmpty {
            let dict = jdict(data)
            array = dict.a("students")
            if array.isEmpty { array = dict.a("list") }
        }
        return array
            .map { Student.parse(jdict($0)) }
            .filter { !$0.studentId.isEmpty }
    }

    // MARK: 考试

    func examList(start: Int = 0, limit: Int = 30) async throws -> (list: [Exam], total: Int) {
        let data = try await request(
            "/v3/exam/list",
            query: ["start": String(start), "limit": String(limit)]
        )
        let dict = jdict(data)
        var array = dict.a("list")
        if array.isEmpty { array = dict.a("exams") }
        let list = array
            .map { Exam.parse(jdict($0)) }
            .filter { !$0.examId.isEmpty }
        let total = dict.i("totalCount") ?? dict.i("total") ?? list.count
        return (list: list, total: total)
    }

    /// v4 overview 与 v3 brief 合并：v4 有排名/均分，brief 有满分与 pid
    func examDetail(examId: String) async throws -> Exam {
        let overviewRaw: Any? = try? await request("/v4/exam/overview", query: ["examId": examId])
        let briefRaw: Any? = try? await request(
            "/v3/exam/\(examId)/brief",
            query: ["withSubPapers": "1"]
        )
        let overview = jdict(overviewRaw)
        let brief = jdict(briefRaw)
        if overview.isEmpty && brief.isEmpty {
            throw ApiError(code: -5, message: "没有取到这场考试的成绩")
        }

        var merged = brief
        for (key, value) in overview { merged[key] = value }

        let briefPapers = brief.a("papers").map { jdict($0) }
        var pidMap: [String: String] = [:]
        var briefMap: [String: JObj] = [:]
        for paper in briefPapers {
            let key = paper.s("paperId")
            if !key.isEmpty {
                pidMap[key] = paper.s("pid")
                briefMap[key] = paper
            }
        }

        let overviewPapers = overview.a("papers")
        if !overviewPapers.isEmpty {
            merged["papers"] = overviewPapers.map { item -> JObj in
                var paper = jdict(item)
                let key = paper.s("paperId")
                if paper.s("pid").isEmpty, let mapped = pidMap[key] {
                    paper["pid"] = mapped
                }
                if paper.d("manfen") == nil, let source = briefMap[key], let manfen = source.d("manfen") {
                    paper["manfen"] = manfen
                }
                return paper
            }
        } else if !briefPapers.isEmpty {
            merged["papers"] = briefPapers
        }
        if let time = brief["time"] { merged["time"] = time }

        var exam = Exam.parse(merged, fallbackId: examId)
        exam.examId = examId
        if exam.name == "未命名考试", !brief.s("name").isEmpty { exam.name = brief.s("name") }
        if exam.manfen == nil { exam.manfen = brief.d("manfen") }

        if (exam.classStuNum ?? 0) == 0 || (exam.gradeStuNum ?? 0) == 0 {
            let v3Raw: Any? = try? await request("/v3/exam/\(examId)/overview")
            let v3 = jdict(v3Raw)
            if (exam.classStuNum ?? 0) == 0 { exam.classStuNum = v3.i("classStuNum") }
            if (exam.gradeStuNum ?? 0) == 0 { exam.gradeStuNum = v3.i("gradeStuNum") }
        }

        return exam
    }

    func paperOverview(examId: String, paperId: String) async throws -> JObj {
        let data = try await request(
            "/v4/exam/paper/overview",
            query: ["examId": examId, "paperId": paperId]
        )
        return jdict(data)
    }

    func distribution(examId: String) async throws -> Distribution {
        let raw: Any? = try? await request(
            "/v4/exam/same-level-analysis",
            query: ["examId": examId]
        )
        let dict = jdict(raw)
        if dict.a("levels").isEmpty {
            let fallback: Any? = try? await request("/v3/exam/\(examId)/same-group-analysis")
            return Distribution.parse(jdict(fallback))
        }
        return Distribution.parse(dict)
    }

    // MARK: 答题卡 / 试题

    func answerPicture(examId: String, paperId: String, pid: String) async throws -> JObj {
        var query: [String: String?] = [:]
        if !pid.isEmpty { query["pid"] = pid }
        let data = try await request(
            "/v3/exam/\(examId)/papers/\(paperId)/answer-picture",
            query: query
        )
        return jdict(data)
    }

    func questionList(examId: String, paperId: String, pid: String) async throws -> [AnswerQuestion] {
        var query: [String: String?] = [:]
        if !pid.isEmpty { query["pid"] = pid }
        let data = try await request(
            "/v3/exam/\(examId)/papers/\(paperId)/question-list",
            query: query
        )
        var array = jarr(data)
        if array.isEmpty {
            let dict = jdict(data)
            array = dict.a("questionList")
            if array.isEmpty { array = dict.a("list") }
        }
        return array.map { item in
            let q = jdict(item)
            var question = AnswerQuestion()
            question.name = q.ss(["name", "shortName", "order"])
            question.manfen = q.d("manfen") ?? 0
            question.score = q.d("score") ?? q.s("scoreS").firstNumber ?? 0
            return question
        }
    }

    // MARK: 错题

    func wrongSubjects(examId: String) async throws -> [WrongSubject] {
        let data = try await request("/v2/wrong-items/overview", query: ["examId": examId])
        var array = jarr(data)
        if array.isEmpty {
            let dict = jdict(data)
            array = dict.a("subjects")
            if array.isEmpty { array = dict.a("list") }
        }
        return array.map { item in
            let d = jdict(item)
            var s = WrongSubject()
            s.subject = d.ss(["subject", "subjectName"])
            s.noReview = d.i("noReview") ?? 0
            s.total = d.i("total") ?? d.i("wrongNum") ?? s.noReview
            return s
        }
        .filter { !$0.subject.isEmpty }
        .sorted { $0.noReview > $1.noReview }
    }

    func wrongItems(examId: String, subject: String) async throws -> [WrongItem] {
        let data = try await request(
            "/v2/wrong-items/exam-items",
            query: ["examId": examId, "subject": subject]
        )
        var array = jarr(data)
        if array.isEmpty {
            let dict = jdict(data)
            array = dict.a("questions")
            if array.isEmpty { array = dict.a("list") }
        }
        return array.map { item in
            let q = jdict(item)
            var row = WrongItem()
            row.id = q.ss(["questionId", "id"])
            row.name = q.ss(["shortName", "name"])
            row.myScore = q.dd(["myScore", "score"])
            row.manfen = q.dd(["manfen", "score"])
            row.myAnswer = q.ss(["myAnswer", "my_answer"])
            row.answer = q.s("answer")
            var knowledges: [String] = []
            for k in q.a("knowledges") {
                if let s = k as? String { knowledges.append(s) }
                else {
                    let name = jdict(k).ss(["name", "knowledgeName"])
                    if !name.isEmpty { knowledges.append(name) }
                }
            }
            row.knowledges = knowledges
            if row.id.isEmpty { row.id = row.name + subject }
            if row.name.isEmpty { row.name = "题目" }
            return row
        }
    }

    // MARK: 分析

    func defeatRatio() async throws -> [DefeatSubject] {
        let data = try await request("/v2/exam/last-significant-exam/defeat-ratio")
        let dict = jdict(data)
        var array = dict.a("subjects")
        if array.isEmpty { array = jarr(data) }
        guard !array.isEmpty else { return [] }
        return array.map { item in
            let s = jdict(item)
            var d = DefeatSubject()
            d.subject = s.s("subject")
            d.gradeDefeat = s.d("gradeDefeatRatio")
            d.classDefeat = s.d("classDefeatRatio")
            return d
        }
        .filter { !$0.subject.isEmpty }
    }

    // MARK: 全校排名用

    func pkClasses(examId: String) async throws -> [String] {
        let data = try await request("/v2/exam/\(examId)/pk-classes")
        var array = jarr(data)
        if array.isEmpty { array = jdict(data).a("classes") }
        return array.compactMap { item -> String? in
            if let name = item as? String { return name.isEmpty ? nil : name }
            let d = jdict(item)
            let name = d.ss(["name", "className"])
            return name.isEmpty ? nil : name
        }
    }

    func pkStudents(examId: String, className: String) async throws -> [(id: String, name: String)] {
        let data = try await request(
            "/v2/exam/\(examId)/pk-students",
            query: ["className": className]
        )
        var array = jarr(data)
        if array.isEmpty {
            let dict = jdict(data)
            array = dict.a("students")
            if array.isEmpty { array = dict.a("list") }
        }
        return array.compactMap { item in
            let d = jdict(item)
            let id = d.ss(["id", "studentId"])
            guard !id.isEmpty else { return nil }
            return (id: id, name: d.ss(["name", "studentName"]))
        }
    }

    func studentExamScore(examId: String, studentId: String) async throws -> RankRow {
        let data = try await request(
            "/v4/exam/student-exam-score",
            query: ["examId": examId, "studentId": studentId]
        )
        let d = jdict(data)
        var row = RankRow()
        row.studentId = studentId
        row.name = d.ss(["studentName", "name"])
        row.total = d.dd(["total", "score"])
        row.papers = d.a("papers").map { PaperScore.parse(jdict($0)) }
        row.absent = (row.total ?? 0) <= 0
        if row.name.isEmpty { row.name = "—" }
        return row
    }
}
