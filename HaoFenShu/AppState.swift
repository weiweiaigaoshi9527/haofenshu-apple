import Foundation
import Combine
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// 抓年段排名用的花名册条目
struct RosterStudent: Sendable {
    var id: String
    var name: String
    var className: String
}

/// 切换孩子时补分数用
struct ChildScore: Sendable {
    var examId: String
    var row: RankRow?
}

@MainActor
final class AppState: ObservableObject {

    enum Phase: Equatable {
        case login
        case main
    }

    enum Section: String, CaseIterable, Identifiable {
        case exams
        case trend
        case rank
        case settings

        var id: String { rawValue }

        var title: String {
            switch self {
            case .exams: return "我的成绩"
            case .trend: return "成绩趋势"
            case .rank: return "全校排名"
            case .settings: return "设置"
            }
        }

        var icon: String {
            switch self {
            case .exams: return "chart.bar.doc.horizontal"
            case .trend: return "chart.line.uptrend.xyaxis"
            case .rank: return "list.number"
            case .settings: return "gearshape"
            }
        }
    }

    // MARK: 状态

    @Published var phase: Phase = .login
    @Published var loading = false
    @Published var loginError: String?
    @Published var loginName = ""
    @Published var roleType = 2
    @Published var remember = true

    @Published var user: Student?
    @Published var exams: [Exam] = []
    @Published var totalExams = 0

    @Published var selectedExam: Exam?
    @Published var examDetail: Exam?
    @Published var detailLoading = false
    @Published var distribution: Distribution?

    @Published var answerSheet: AnswerSheet?
    @Published var answerSubject = ""
    @Published var answerLoading = false
    @Published var answerError: String?

    @Published var wrongSubjects: [WrongSubject] = []
    @Published var wrongItems: [WrongItem] = []
    @Published var wrongSubject = ""
    @Published var wrongLoading = false

    @Published var defeatSubjects: [DefeatSubject] = []

    @Published var rankResult: GradeRankResult?
    @Published var rankFetching = false
    @Published var rankProgress = 0
    @Published var rankTotal = 0
    @Published var rankError: String?
    @Published var rankExamId = ""

    @Published var trendPoints: [TrendPoint] = []
    @Published var subjectTrend: [TrendPoint] = []
    @Published var trendSubject = ""
    @Published var trendLoading = false

    @Published var children: [Student] = []
    @Published var childrenLoading = false

    @Published var toast: String?

    // MARK: 内部

    private let api = HfsAPI()
    @Published private var cache: [String: Exam] = [:]
    private var answerCache: [String: AnswerSheet] = [:]
    private var wrongItemCache: [String: [WrongItem]] = [:]
    private var loadingDetailIds: Set<String> = []
    private var loadedDefeatExam = ""
    private var wrongLoadedExam = ""
    private var didBootstrap = false
    private(set) var ownStudentId = ""

    init() {
        loginName = UserDefaults.standard.string(forKey: "loginName") ?? ""
        roleType = UserDefaults.standard.object(forKey: "roleType") as? Int ?? 2
        remember = UserDefaults.standard.object(forKey: "remember") as? Bool ?? true
        exams = ArchiveStore.loadExams()
        totalExams = exams.count
    }

    // MARK: - 启动与登录

    func bootstrap() async {
        guard !didBootstrap else { return }
        didBootstrap = true
        refreshTrends()

        let token = Keychain.get("token") ?? ""
        guard !token.isEmpty else {
            phase = .login
            return
        }
        api.setToken(token)
        do {
            try await refreshUser()
            phase = .main
            await loadExams()
        } catch {
            if let apiError = error as? ApiError, apiError.isAuthExpired {
                Keychain.delete("token")
                api.setToken("")
                phase = .login
                loginError = "登录已过期，请重新登录"
            } else if !exams.isEmpty {
                phase = .main
                showToast("网络不可用，正在显示本地存档")
            } else {
                phase = .login
                loginError = message(for: error)
            }
        }
    }

    func performLogin(loginName rawName: String, password: String, rememberPassword: Bool) async {
        let name = rawName.trimmed
        guard !name.isEmpty, !password.isEmpty else {
            loginError = "请输入手机号和密码"
            return
        }
        loading = true
        loginError = nil
        do {
            let token = try await api.login(loginName: name, password: password, roleType: roleType)
            Keychain.set(token, for: "token")
            if rememberPassword {
                Keychain.set(password, for: "password")
            } else {
                Keychain.delete("password")
            }
            remember = rememberPassword
            self.loginName = name
            UserDefaults.standard.set(name, forKey: "loginName")
            UserDefaults.standard.set(roleType, forKey: "roleType")
            UserDefaults.standard.set(rememberPassword, forKey: "remember")

            try await refreshUser()
            phase = .main
            loading = false
            await loadExams()
        } catch {
            loading = false
            loginError = message(for: error)
        }
    }

    func logout() {
        Keychain.delete("token")
        Keychain.delete("password")
        api.setToken("")
        user = nil
        ownStudentId = ""
        exams = []
        selectedExam = nil
        examDetail = nil
        cache = [:]
        answerCache = [:]
        wrongItemCache = [:]
        resetExamScopedData()
        phase = .login
        loginError = nil
    }

    private func refreshUser() async throws {
        let student = try await api.snapshot()
        user = student
        if ownStudentId.isEmpty { ownStudentId = student.studentId }
    }

    var isViewingOtherChild: Bool {
        guard let user, !ownStudentId.isEmpty else { return false }
        return user.studentId != ownStudentId
    }

    // MARK: - 考试列表

    func loadExams(showError: Bool = false) async {
        do {
            let (list, total) = try await api.examList()
            var sorted = list.sorted { ($0.time ?? .distantPast) > ($1.time ?? .distantPast) }
            if isViewingOtherChild {
                sorted = await hydrateForViewer(sorted)
            }
            exams = sorted
            totalExams = max(total, exams.count)
            ArchiveStore.saveExams(exams)
            refreshTrends()
        } catch {
            if exams.isEmpty || showError { showToast(message(for: error)) }
        }
    }

    private func hydrateForViewer(_ list: [Exam]) async -> [Exam] {
        guard let me = user, isViewingOtherChild else { return list }
        let api = self.api
        var updated = list
        for batch in list.chunked(6) {
            let part = await withTaskGroup(of: ChildScore.self) { group -> [ChildScore] in
                for exam in batch {
                    group.addTask {
                        let row = try? await api.studentExamScore(examId: exam.examId, studentId: me.studentId)
                        return ChildScore(examId: exam.examId, row: row)
                    }
                }
                var all: [ChildScore] = []
                for await item in group { all.append(item) }
                return all
            }
            for item in part {
                guard let row = item.row,
                      let index = updated.firstIndex(where: { $0.examId == item.examId }) else { continue }
                updated[index].score = row.total
                updated[index].papers = row.papers
                if updated[index].manfen == nil {
                    let sum = row.papers.reduce(0) { $0 + ($1.manfen ?? 0) }
                    if sum > 0 { updated[index].manfen = sum }
                }
            }
        }
        return updated
    }

    func refreshTrends() {
        trendPoints = exams
            .filter { ($0.score ?? 0) > 0 }
            .sorted { ($0.time ?? .distantPast) < ($1.time ?? .distantPast) }
            .map { exam in
                TrendPoint(
                    id: exam.examId,
                    name: exam.name,
                    date: exam.time ?? Date(timeIntervalSince1970: 0),
                    score: exam.score ?? 0,
                    manfen: exam.manfen ?? 0,
                    rank: Int(exam.gradeRank ?? "")
                )
            }
    }

    var latestExam: Exam? { exams.first }

    var subjectNames: [String] {
        var set = Set<String>()
        for exam in exams {
            for paper in exam.papers where !paper.subject.isEmpty { set.insert(paper.subject) }
        }
        for exam in cache.values {
            for paper in exam.papers where !paper.subject.isEmpty { set.insert(paper.subject) }
        }
        if let detail = examDetail {
            for paper in detail.papers where !paper.subject.isEmpty { set.insert(paper.subject) }
        }
        return set.sorted { Exam.subjectIndex($0) < Exam.subjectIndex($1) }
    }

    // MARK: - 考试详情

    func openExam(_ exam: Exam) {
        selectedExam = exam
        resetExamScopedData()
        examDetail = cache[exam.examId] ?? ArchiveStore.loadDetail(exam.examId) ?? exam
        Task { await loadDetail(exam) }
    }

    func ensureDetail(_ exam: Exam) async {
        if selectedExam?.examId != exam.examId {
            selectedExam = exam
            resetExamScopedData()
            examDetail = cache[exam.examId] ?? ArchiveStore.loadDetail(exam.examId) ?? exam
        } else if examDetail == nil {
            examDetail = cache[exam.examId] ?? ArchiveStore.loadDetail(exam.examId) ?? exam
        }
        if cache[exam.examId] == nil {
            await loadDetail(exam)
        }
    }

    func closeExam() {
        selectedExam = nil
        examDetail = nil
        resetExamScopedData()
    }

    private func loadDetail(_ exam: Exam) async {
        guard !loadingDetailIds.contains(exam.examId) else { return }
        loadingDetailIds.insert(exam.examId)
        detailLoading = true
        defer {
            loadingDetailIds.remove(exam.examId)
            detailLoading = !loadingDetailIds.isEmpty
        }
        do {
            var full: Exam
            if isViewingOtherChild, let me = user {
                let row = try await api.studentExamScore(examId: exam.examId, studentId: me.studentId)
                full = exam
                full.score = row.total
                full.papers = row.papers
                if full.manfen == nil {
                    let sum = row.papers.reduce(0) { $0 + ($1.manfen ?? 0) }
                    if sum > 0 { full.manfen = sum }
                }
            } else {
                full = try await api.examDetail(examId: exam.examId)
            }

            if full.score == nil { full.score = exam.score }
            if full.manfen == nil { full.manfen = exam.manfen }
            if full.time == nil { full.time = exam.time }
            if full.papers.isEmpty { full.papers = exam.papers }

            cache[exam.examId] = full
            if selectedExam?.examId == exam.examId { examDetail = full }
            if let index = exams.firstIndex(where: { $0.examId == exam.examId }) {
                exams[index] = full
            }
            ArchiveStore.saveDetail(full)

            if !isViewingOtherChild {
                await loadDistribution(exam.examId)
                await loadPaperStats(exam.examId)
            }
        } catch {
            showToast(message(for: error))
        }
    }

    private func loadDistribution(_ examId: String) async {
        guard !isViewingOtherChild else { return }
        if let dist = try? await api.distribution(examId: examId) {
            if selectedExam?.examId == examId { distribution = dist }
        }
    }

    private func loadPaperStats(_ examId: String) async {
        guard !isViewingOtherChild else { return }
        guard var exam = (examDetail?.examId == examId ? examDetail : cache[examId]) else { return }
        var changed = false
        for index in exam.papers.indices {
            let paper = exam.papers[index]
            if paper.paperId.isEmpty { continue }
            if paper.classAvg != nil && paper.gradeAvg != nil && paper.classMax != nil { continue }
            guard let stats = try? await api.paperOverview(examId: examId, paperId: paper.paperId) else { continue }
            var updated = exam.papers[index]
            if updated.classAvg == nil { updated.classAvg = stats.shield("classAvg") }
            if updated.gradeAvg == nil { updated.gradeAvg = stats.shield("gradeAvg") }
            if updated.classMax == nil { updated.classMax = stats.shield("classMax") }
            if updated.gradeMax == nil { updated.gradeMax = stats.shield("gradeMax") }
            if updated.classRank == nil { updated.classRank = PaperScore.rankValue(stats.firstValue(["classRank"])) }
            if updated.gradeRank == nil { updated.gradeRank = PaperScore.rankValue(stats.firstValue(["gradeRank"])) }
            exam.papers[index] = updated
            changed = true
        }
        if changed {
            cache[examId] = exam
            if selectedExam?.examId == examId { examDetail = exam }
            ArchiveStore.saveDetail(exam)
        }
    }

    var currentExam: Exam? {
        if let selectedExam, let examDetail, examDetail.examId == selectedExam.examId {
            return examDetail
        }
        return examDetail ?? selectedExam
    }

    // MARK: - 答题卡

    func loadAnswer(_ subject: String) async {
        guard let exam = currentExam,
              let paper = exam.papers.first(where: { $0.subject == subject }) else { return }
        answerSubject = subject
        let key = exam.examId + "|" + subject
        if let cached = answerCache[key] {
            answerSheet = cached
            answerError = nil
            return
        }
        answerLoading = true
        answerError = nil
        answerSheet = nil
        do {
            let raw = try await api.answerPicture(examId: exam.examId, paperId: paper.paperId, pid: paper.pid)
            let sheet = AnswerSheet.parse(raw)
            answerCache[key] = sheet
            if answerSubject == subject { answerSheet = sheet }
        } catch {
            if answerSubject == subject { answerError = message(for: error) }
        }
        answerLoading = false
    }

    // MARK: - 错题

    func loadWrongSubjects(force: Bool = false) async {
        guard let exam = currentExam else { return }
        if !force && wrongLoadedExam == exam.examId && !wrongSubjects.isEmpty { return }
        wrongLoadedExam = exam.examId
        wrongLoading = true
        wrongSubjects = []
        wrongItems = []
        if let list = try? await api.wrongSubjects(examId: exam.examId) {
            wrongSubjects = list
            if wrongSubject.isEmpty || !list.contains(where: { $0.subject == wrongSubject }) {
                wrongSubject = list.first?.subject ?? ""
            }
            let first = wrongSubject
            if !first.isEmpty {
                await loadWrongItems(first)
            }
        }
        wrongLoading = false
    }

    func loadWrongItems(_ subject: String) async {
        guard let exam = currentExam else { return }
        wrongSubject = subject
        let key = exam.examId + "|" + subject
        if let cached = wrongItemCache[key] {
            wrongItems = cached
            return
        }
        wrongLoading = true
        wrongItems = []
        if let items = try? await api.wrongItems(examId: exam.examId, subject: subject) {
            wrongItemCache[key] = items
            if wrongSubject == subject { wrongItems = items }
        }
        wrongLoading = false
    }

    // MARK: - 分析

    func loadDefeat() async {
        guard let exam = currentExam, loadedDefeatExam != exam.examId else { return }
        loadedDefeatExam = exam.examId
        defeatSubjects = []
        if let list = try? await api.defeatRatio() {
            defeatSubjects = list
        }
    }

    // MARK: - 全校排名

    func startRankFetch() async {
        guard let exam = currentExam else { return }
        await startRankFetch(for: exam)
    }

    func startRankFetch(for exam: Exam) async {
        guard let me = user, !rankFetching else { return }
        guard !isViewingOtherChild else {
            rankError = "官方只开放本人的排名数据，切换到其他孩子时不支持抓取"
            return
        }

        rankFetching = true
        rankExamId = exam.examId
        rankError = nil
        rankResult = nil
        rankProgress = 0
        rankTotal = 0

        do {
            let classes = try await api.pkClasses(examId: exam.examId)
            guard !classes.isEmpty else {
                throw ApiError(code: -10, message: "没有取到班级列表")
            }

            let api = self.api
            var roster: [RosterStudent] = []
            var rosterDone = 0
            rankTotal = classes.count
            for batch in classes.chunked(8) {
                let part = await withTaskGroup(of: [RosterStudent].self) { group -> [[RosterStudent]] in
                    for className in batch {
                        group.addTask {
                            let list = (try? await api.pkStudents(examId: exam.examId, className: className)) ?? []
                            return list.map { RosterStudent(id: $0.id, name: $0.name, className: className) }
                        }
                    }
                    var all: [[RosterStudent]] = []
                    for await item in group { all.append(item) }
                    return all
                }
                for item in part { roster.append(contentsOf: item) }
                rosterDone += batch.count
                rankProgress = rosterDone
            }

            if !me.studentId.isEmpty && !roster.contains(where: { $0.id == me.studentId }) {
                roster.append(RosterStudent(id: me.studentId, name: me.displayName, className: me.className))
            }
            guard !roster.isEmpty else {
                throw ApiError(code: -11, message: "没有取到学生名单")
            }

            var rows: [RankRow] = []
            var done = 0
            rankTotal = roster.count
            rankProgress = 0
            for batch in roster.chunked(32) {
                let part = await withTaskGroup(of: RankRow.self) { group -> [RankRow] in
                    for student in batch {
                        group.addTask {
                            do {
                                var row = try await api.studentExamScore(examId: exam.examId, studentId: student.id)
                                row.className = student.className
                                row.isMe = student.id == me.studentId
                                if row.name.isEmpty || row.name == "—" {
                                    row.name = student.name.isEmpty ? "—" : student.name
                                }
                                return row
                            } catch {
                                var row = RankRow()
                                row.studentId = student.id
                                row.name = student.name
                                row.className = student.className
                                row.absent = true
                                row.isMe = student.id == me.studentId
                                return row
                            }
                        }
                    }
                    var all: [RankRow] = []
                    for await item in group { all.append(item) }
                    return all
                }
                rows.append(contentsOf: part)
                done += batch.count
                rankProgress = done
            }

            rankResult = GradeRankResult.build(rows: rows)
            rankFetching = false
        } catch {
            rankFetching = false
            rankError = message(for: error)
        }
    }

    func clearRank() {
        rankResult = nil
        rankError = nil
        rankProgress = 0
        rankTotal = 0
        rankExamId = ""
    }

    // MARK: - 趋势

    func prepareTrend() async {
        refreshTrends()
        await warmLatestDetail()
        if trendSubject.isEmpty || !subjectNames.contains(trendSubject) {
            if let first = subjectNames.first {
                await loadSubjectTrend(first)
            }
        }
    }

    private func warmLatestDetail() async {
        guard !isViewingOtherChild else { return }
        guard let latest = exams.first, cache[latest.examId] == nil else { return }
        if let full = try? await api.examDetail(examId: latest.examId) {
            cache[latest.examId] = full
        }
    }

    func loadSubjectTrend(_ subject: String) async {
        guard !subject.isEmpty else { return }
        trendSubject = subject
        trendLoading = true
        let recent = exams
            .filter { ($0.score ?? 0) > 0 }
            .sorted { ($0.time ?? .distantPast) > ($1.time ?? .distantPast) }
            .prefix(15)

        var points: [TrendPoint] = []
        for exam in recent.reversed() {
            var detail = cache[exam.examId]
            if detail == nil {
                if isViewingOtherChild, let me = user {
                    if let row = try? await api.studentExamScore(examId: exam.examId, studentId: me.studentId) {
                        var merged = exam
                        merged.score = row.total
                        merged.papers = row.papers
                        if merged.manfen == nil {
                            let sum = row.papers.reduce(0) { $0 + ($1.manfen ?? 0) }
                            if sum > 0 { merged.manfen = sum }
                        }
                        detail = merged
                        cache[exam.examId] = merged
                    }
                } else if let loaded = try? await api.examDetail(examId: exam.examId) {
                    detail = loaded
                    cache[exam.examId] = loaded
                }
            }
            guard let detail,
                  let paper = detail.papers.first(where: { $0.subject == subject }),
                  let score = paper.score else { continue }
            points.append(TrendPoint(
                id: exam.examId,
                name: detail.name,
                date: detail.time ?? exam.time ?? Date(timeIntervalSince1970: 0),
                score: score,
                manfen: paper.manfen ?? 0,
                rank: Int(paper.gradeRank ?? "")
            ))
        }
        subjectTrend = points
        trendLoading = false
    }

    // MARK: - 孩子

    func loadChildren() async {
        guard !childrenLoading else { return }
        childrenLoading = true
        if let list = try? await api.relatedStudents() {
            children = list
        }
        if children.isEmpty, let me = user {
            children = [me]
        }
        childrenLoading = false
    }

    func switchChild(_ child: Student) async {
        guard child.studentId != user?.studentId else { return }
        user = child
        selectedExam = nil
        examDetail = nil
        cache = [:]
        answerCache = [:]
        wrongItemCache = [:]
        wrongLoadedExam = ""
        resetExamScopedData()
        await loadExams()
        showToast("已切换到 \(child.displayName)")
    }

    // MARK: - 缓存

    func clearCache() {
        ArchiveStore.clear()
        URLCache.shared.removeAllCachedResponses()
        cache = [:]
        answerCache = [:]
        wrongItemCache = [:]
        showToast("本地缓存已清理")
    }

    // MARK: - 工具

    private func resetExamScopedData() {
        distribution = nil
        answerSheet = nil
        answerSubject = ""
        answerError = nil
        wrongSubjects = []
        wrongItems = []
        wrongSubject = ""
        wrongLoadedExam = ""
        defeatSubjects = []
        loadedDefeatExam = ""
        rankResult = nil
        rankError = nil
        rankProgress = 0
        rankTotal = 0
        rankExamId = ""
    }

    func message(for error: Error) -> String {
        if let apiError = error as? ApiError {
            switch apiError.code {
            case 3001: return "手机号或密码错误"
            case 3002: return "登录已过期，请重新登录"
            case 4046: return "密码已被冻结，请到好分数 App 处理"
            case 2001: return "该功能需要好分数会员"
            case 9104: return "考试信息不匹配"
            case 9937: return "该科目暂未开放"
            default: return apiError.message
            }
        }
        if let urlError = error as? URLError, urlError.code == .cancelled {
            return "请求已取消"
        }
        return error.localizedDescription
    }

    func showToast(_ text: String) {
        toast = text
        Task {
            try? await Task.sleep(for: .seconds(2.4))
            if toast == text { toast = nil }
        }
    }
}
