import SwiftUI
import UniformTypeIdentifiers

struct ExamDetailView: View {

    let exam: Exam

    @EnvironmentObject private var app: AppState

    @State private var tab: DetailTab = .overview
    @State private var showExporter = false
    @State private var exportDoc = CSVDocument()
    @State private var exportName = "成绩单"
    @State private var showChildren = false

    init(exam: Exam) {
        self.exam = exam
    }

    enum DetailTab: String, CaseIterable, Identifiable {
        case overview = "概览"
        case subjects = "科目"
        case paper = "试题 / 答题卡"
        case wrong = "错题整理"
        case analysis = "分析建议"

        var id: String { rawValue }
    }

    private var current: Exam {
        if let detail = app.examDetail, detail.examId == exam.examId { return detail }
        return app.currentExam ?? exam
    }

    var body: some View {
        VStack(spacing: 0) {
#if os(macOS)
            macBar
#endif
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    hero
                    estimateCard
                    tabBar
                    content
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 16)
                .frame(maxWidth: 1080)
                .frame(maxWidth: .infinity)
            }
        }
        .background(HFTheme.bg)
#if os(iOS)
        .navigationTitle(current.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("导出成绩 CSV") { prepareExport() }
                    Button("复制成绩摘要") { copySummary() }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
            }
        }
#endif
        .fileExporter(
            isPresented: $showExporter,
            document: exportDoc,
            contentType: .commaSeparatedText,
            defaultFilename: exportName
        ) { _ in }
        .sheet(isPresented: $showChildren) {
            ChildPickerView()
                .environmentObject(app)
        }
        .task { await app.ensureDetail(exam) }
    }

    // MARK: - Mac 顶栏

#if os(macOS)
    private var macBar: some View {
        HStack(spacing: 12) {
            Button {
                app.closeExam()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(HFTheme.text)
                    .frame(width: 30, height: 30)
                    .background(HFTheme.cardAlt)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(current.name)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(HFTheme.text)
                    .lineLimit(1)
                Text("\(current.typeName) · \(Fmt.date(current.time)) · \(current.papers.count) 个科目")
                    .font(.system(size: 10.5))
                    .foregroundStyle(HFTheme.subtext)
            }

            Spacer(minLength: 8)

            Button {
                Task { await app.loadChildren() }
                showChildren = true
            } label: {
                Label("切换孩子 / 账号", systemImage: "person.2")
                    .font(.system(size: 11.5))
            }
            .buttonStyle(.bordered)

            Button {
                copySummary()
            } label: {
                Label("复制成绩", systemImage: "doc.on.doc")
                    .font(.system(size: 11.5))
            }
            .buttonStyle(.bordered)

            Menu {
                Button("导出成绩 CSV") { prepareExport() }
                if let exam = app.currentExam, !exam.papers.isEmpty {
                    Button("复制成绩摘要") { copySummary() }
                }
            } label: {
                Label("导出", systemImage: "square.and.arrow.up")
                    .font(.system(size: 11.5))
            }
            .menuStyle(.borderlessButton)
            .frame(width: 78)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 11)
        .background(HFTheme.bg)
        .overlay(
            Rectangle().fill(HFTheme.stroke).frame(height: 1),
            alignment: .bottom
        )
    }
#endif

    // MARK: - 头图

    private var hero: some View {
        VStack(alignment: .leading, spacing: 16) {
#if os(macOS)
            HStack(alignment: .top, spacing: 18) {
                heroScore
                Spacer(minLength: 0)
                rankGrid
                    .frame(maxWidth: 420)
            }
#else
            heroScore
            rankGrid
#endif
        }
        .padding(18)
        .background(
            ZStack {
                LinearGradient(
                    colors: [HFTheme.cardAlt, HFTheme.card],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [HFTheme.accent.opacity(0.12), Color.clear],
                    center: .topLeading,
                    startRadius: 10,
                    endRadius: 380
                )
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(HFTheme.accent.opacity(0.16), lineWidth: 1)
        )
    }

    private var heroScore: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                TagPill(text: current.typeName, color: HFTheme.accent)
                if current.isPartial {
                    TagPill(text: "部分科目已发布", color: HFTheme.subtext)
                }
                if app.detailLoading {
                    ProgressView().controlSize(.mini).tint(HFTheme.accent)
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(Fmt.score(current.score))
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                    .foregroundStyle(HFTheme.accent)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let manfen = current.manfen {
                    Text("/" + Fmt.score(manfen))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(HFTheme.subtext)
                }
            }

            HStack(spacing: 10) {
                Text("总分")
                    .font(.system(size: 10.5))
                    .foregroundStyle(HFTheme.subtext)
                if let rate = current.scoreRate {
                    Text("得分率 \(Fmt.percent(rate))")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(HFTheme.text)
                }
                Text(Fmt.date(current.time))
                    .font(.system(size: 10.5))
                    .foregroundStyle(HFTheme.subtext)
            }
        }
    }

    private var rankGrid: some View {
        let beat = app.distribution?.beat
        let maxScore = current.gradeMax ?? current.classMax
        return HStack(spacing: 8) {
            RankBox(label: "班级排名", value: Fmt.rank(current.classRank))
            RankBox(label: "年级排名", value: Fmt.rank(current.gradeRank))
            RankBox(label: "击败同级", value: beat.map { "\(Int($0.rounded()))%" } ?? "—")
            RankBox(label: "最高分", value: maxScore.map { Fmt.score($0) } ?? "—")
        }
    }

    // MARK: - 排名估算

    @ViewBuilder
    private var estimateCard: some View {
        if Int(current.gradeRank ?? "") == nil {
            let dist = app.distribution
            let myScore = dist?.myScore ?? current.score
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "function")
                        .font(.system(size: 11))
                        .foregroundStyle(HFTheme.accent)
                    Text("排名估算")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(HFTheme.text)
                    Text("非官方")
                        .font(.system(size: 9.5))
                        .foregroundStyle(HFTheme.subtext)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(HFTheme.cardAlt)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    Spacer()
                }

                if let dist, let myScore, let estimate = dist.estimate(myScore: myScore, gradeTotal: current.gradeStuNum ?? 0) {
                    Text("按年级分数段人数推算，位置大约在 第 \(estimate.low)–\(estimate.high) 名 / 共 \(estimate.total) 人。")
                        .font(.system(size: 12))
                        .foregroundStyle(HFTheme.text)
                } else if let beat = dist?.beat {
                    Text("学校隐藏了数字排名，但官方公布击败率 \(Int(beat.rounded()))%，可作为位置参考。")
                        .font(.system(size: 12))
                        .foregroundStyle(HFTheme.text)
                } else if app.detailLoading {
                    Text("正在读取分数段数据…")
                        .font(.system(size: 12))
                        .foregroundStyle(HFTheme.subtext)
                } else {
                    Text("学校隐藏了这场考试的数字排名，也没有可用的分数段分布或击败率数据，无法估算。")
                        .font(.system(size: 12))
                        .foregroundStyle(HFTheme.subtext)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(HFTheme.card)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(HFTheme.stroke, lineWidth: 1)
            )
        }
    }

    // MARK: - 页签

    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 5) {
                ForEach(DetailTab.allCases) { item in
                    Button {
                        tab = item
                    } label: {
                        Text(item.rawValue)
                            .font(.system(size: 12, weight: tab == item ? .semibold : .regular))
                            .foregroundStyle(tab == item ? accentOnDark : HFTheme.subtext)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .background(tab == item ? HFTheme.accent : Color.clear)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(HFTheme.card)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(HFTheme.stroke, lineWidth: 1))
        }
    }

    private var accentOnDark: Color {
#if os(macOS)
        Color.black.opacity(0.85)
#else
        Color.white
#endif
    }

    // MARK: - 内容

    @ViewBuilder
    private var content: some View {
        switch tab {
        case .overview:
            OverviewSection(exam: current)
        case .subjects:
            SubjectsSection(exam: current)
        case .paper:
            PaperSection(exam: current)
        case .wrong:
            WrongSection(exam: current)
        case .analysis:
            AnalysisSection(exam: current)
        }
    }

    // MARK: - 导出

    private func prepareExport() {
        exportDoc = CSVDocument(text: Exporter.examCSV(current, student: app.user))
        let safeName = current.name.replacingOccurrences(of: "/", with: "-")
        exportName = "成绩单-\(safeName)"
        showExporter = true
    }

    private func copySummary() {
        Platform.copy(Exporter.summary(current, student: app.user))
        app.showToast("成绩摘要已复制")
    }
}

// MARK: - 概览

struct OverviewSection: View {

    let exam: Exam
    @EnvironmentObject private var app: AppState

    var body: some View {
        VStack(spacing: 14) {
            SectionCard("各科成绩", subtitle: "名次为班级 / 年级位置，绿色表示高于班均") {
#if os(macOS)
                subjectTable
#else
                subjectList
#endif
            }

            if let dist = app.distribution, !dist.levels.isEmpty {
                SectionCard("年级分数段分布", subtitle: "共 \(dist.totalGradeCount) 人") {
                    DistBars(levels: dist.levels, myScore: dist.myScore ?? exam.score)
                }
            }

            if exam.classAvg != nil || exam.gradeAvg != nil {
                SectionCard("总分对比", subtitle: nil) {
                    let maxValue = max(max(exam.score ?? 0, exam.classAvg ?? 0), max(exam.gradeAvg ?? 0, max(exam.gradeMax ?? 0, 1)))
                    VStack(spacing: 8) {
                        CompareBar(title: "我的", value: exam.score, maxValue: maxValue, tint: HFTheme.accent)
                        if exam.classAvg != nil {
                            CompareBar(title: "班级均分", value: exam.classAvg, maxValue: maxValue, tint: HFTheme.green.opacity(0.8))
                        }
                        if exam.gradeAvg != nil {
                            CompareBar(title: "年级均分", value: exam.gradeAvg, maxValue: maxValue, tint: HFTheme.subtext)
                        }
                    }
                }
            }
        }
    }

    // MARK: 表格（Mac）

#if os(macOS)
    private var subjectTable: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text("科目").frame(width: 92, alignment: .leading)
                Text("得分").frame(width: 62, alignment: .trailing)
                Text("满分").frame(width: 54, alignment: .trailing)
                Text("得分率").frame(maxWidth: .infinity, alignment: .leading)
                Text("班级").frame(width: 54, alignment: .center)
                Text("年级").frame(width: 54, alignment: .center)
                Text("班均").frame(width: 58, alignment: .trailing)
                Text("级均").frame(width: 58, alignment: .trailing)
                Text("班最高").frame(width: 62, alignment: .trailing)
                Text("级最高").frame(width: 62, alignment: .trailing)
            }
            .font(.system(size: 10.5))
            .foregroundStyle(HFTheme.subtext)
            .padding(.vertical, 8)

            Rectangle().fill(HFTheme.stroke).frame(height: 1)

            ForEach(exam.sortedPapers) { paper in
                HStack(spacing: 0) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(dotColor(paper))
                            .frame(width: 5, height: 5)
                        Text(paper.subject)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(HFTheme.text)
                    }
                    .frame(width: 92, alignment: .leading)

                    Text(Fmt.score(paper.score))
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(HFTheme.text)
                        .monospacedDigit()
                        .frame(width: 62, alignment: .trailing)

                    Text(Fmt.score(paper.manfen))
                        .font(.system(size: 11))
                        .foregroundStyle(HFTheme.subtext)
                        .frame(width: 54, alignment: .trailing)

                    HStack(spacing: 7) {
                        RateBar(rate: paper.rate, tint: HFTheme.accent)
                            .frame(width: 96)
                        Text(Fmt.percent(paper.rate))
                            .font(.system(size: 10.5))
                            .foregroundStyle(HFTheme.subtext)
                            .frame(width: 34, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    rankCell(paper.classRank).frame(width: 54)
                    rankCell(paper.gradeRank).frame(width: 54)
                    avgCell(paper.classAvg).frame(width: 58)
                    avgCell(paper.gradeAvg).frame(width: 58)
                    avgCell(paper.classMax).frame(width: 62)
                    avgCell(paper.gradeMax).frame(width: 62)
                }
                .padding(.vertical, 8)
                .background(isBelowClass(paper) ? HFTheme.red.opacity(0.05) : Color.clear)

                Rectangle().fill(HFTheme.stroke.opacity(0.7)).frame(height: 1)
            }
        }
    }
#endif

    private var subjectList: some View {
        VStack(spacing: 10) {
            ForEach(exam.sortedPapers) { paper in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        HStack(spacing: 6) {
                            Circle().fill(dotColor(paper)).frame(width: 5, height: 5)
                            Text(paper.subject)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(HFTheme.text)
                        }
                        Spacer()
                        Text(Fmt.score(paper.score, manfen: paper.manfen))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(HFTheme.text)
                            .monospacedDigit()
                        Text(Fmt.percent(paper.rate))
                            .font(.system(size: 10.5))
                            .foregroundStyle(HFTheme.subtext)
                            .frame(width: 36, alignment: .trailing)
                    }
                    RateBar(rate: paper.rate, tint: isBelowClass(paper) ? HFTheme.red : HFTheme.accent)
                    HStack(spacing: 12) {
                        smallStat("班级", Fmt.rankShort(paper.classRank))
                        smallStat("年级", Fmt.rankShort(paper.gradeRank))
                        smallStat("班均", avgText(paper.classAvg))
                        smallStat("级均", avgText(paper.gradeAvg))
                    }
                }
                .padding(12)
                .background(HFTheme.cardAlt)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }

    private func smallStat(_ title: String, _ value: String) -> some View {
        HStack(spacing: 3) {
            Text(title)
                .font(.system(size: 9.5))
                .foregroundStyle(HFTheme.subtext)
            Text(value)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(HFTheme.text)
        }
    }

    private func rankCell(_ value: String?) -> some View {
        Text(Fmt.rankShort(value))
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(value == nil || Fmt.rankShort(value) == "屏蔽" ? HFTheme.subtext : HFTheme.text)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    private func avgCell(_ value: Double?) -> some View {
        Text(avgText(value))
            .font(.system(size: 11))
            .foregroundStyle(value == nil ? HFTheme.subtext.opacity(0.7) : HFTheme.subtext)
            .monospacedDigit()
    }

    private func avgText(_ value: Double?) -> String {
        guard let value else { return "未公布" }
        return Fmt.score(value)
    }

    private func dotColor(_ paper: PaperScore) -> Color {
        if isBelowClass(paper) { return HFTheme.red }
        if paper.rate != nil { return HFTheme.green }
        return HFTheme.subtext.opacity(0.4)
    }

    private func isBelowClass(_ paper: PaperScore) -> Bool {
        guard let score = paper.score, let avg = paper.classAvg else { return false }
        return score < avg
    }
}

// MARK: - 对比条

struct CompareBar: View {

    var title: String
    var value: Double?
    var maxValue: Double
    var tint: Color

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 10.5))
                .foregroundStyle(HFTheme.subtext)
                .frame(width: 52, alignment: .leading)

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(HFTheme.stroke)
                    Capsule()
                        .fill(tint)
                        .frame(width: geometry.size.width * ratio)
                }
            }
            .frame(height: 7)

            Text(value == nil ? "未公布" : Fmt.score(value))
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(HFTheme.text)
                .monospacedDigit()
                .frame(width: 48, alignment: .trailing)
        }
    }

    private var ratio: CGFloat {
        guard let value, maxValue > 0 else { return 0 }
        return CGFloat(max(0, min(1, value / maxValue)))
    }
}

// MARK: - 分数段

struct DistBars: View {

    var levels: [DistLevel]
    var myScore: Double?

    var body: some View {
        let maxCount = max(levels.map { $0.gradeCount }.max() ?? 1, 1)
        return VStack(spacing: 7) {
            ForEach(levels) { level in
                HStack(spacing: 8) {
                    Text("\(Fmt.score(level.minScore)) – \(Fmt.score(level.maxScore))")
                        .font(.system(size: 10.5))
                        .foregroundStyle(isMine(level) ? HFTheme.accent : HFTheme.subtext)
                        .frame(width: 88, alignment: .leading)

                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            Capsule().fill(HFTheme.stroke)
                            Capsule()
                                .fill(isMine(level) ? HFTheme.accent : HFTheme.accent.opacity(0.35))
                                .frame(width: geometry.size.width * CGFloat(level.gradeCount) / CGFloat(maxCount))
                        }
                    }
                    .frame(height: 8)

                    Text("\(level.gradeCount) 人")
                        .font(.system(size: 10))
                        .foregroundStyle(HFTheme.subtext)
                        .monospacedDigit()
                        .frame(width: 50, alignment: .trailing)
                }
            }
        }
    }

    private func isMine(_ level: DistLevel) -> Bool {
        guard let myScore else { return false }
        return myScore >= level.minScore && myScore <= level.maxScore
    }
}

// MARK: - 科目进阶

struct SubjectsSection: View {

    let exam: Exam
    @EnvironmentObject private var app: AppState
    @State private var subject = ""

    private var papers: [PaperScore] { exam.sortedPapers }

    private var current: PaperScore? {
        papers.first { $0.subject == subject } ?? papers.first
    }

    var body: some View {
        VStack(spacing: 14) {
            if !papers.isEmpty {
                SubjectChips(items: papers.map { $0.subject }, selection: current?.subject ?? "") { name in
                    subject = name
                }
            }

            if let paper = current {
                SectionCard(paper.subject, subtitle: "本场得分与班级 / 年级对比") {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(Fmt.score(paper.score))
                                .font(.system(size: 38, weight: .bold, design: .rounded))
                                .foregroundStyle(HFTheme.accent)
                                .monospacedDigit()
                            Text("/ " + Fmt.score(paper.manfen))
                                .font(.system(size: 12.5))
                                .foregroundStyle(HFTheme.subtext)
                            Spacer()
                            if let rate = paper.rate {
                                Text("得分率 \(Fmt.percent(rate))")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(HFTheme.text)
                            }
                        }

                        RateBar(rate: paper.rate, tint: HFTheme.accent, height: 8)

                        HStack(spacing: 8) {
                            RankBox(label: "班级排名", value: Fmt.rank(paper.classRank))
                            RankBox(label: "年级排名", value: Fmt.rank(paper.gradeRank))
                            RankBox(label: "班最高", value: paper.classMax.map { Fmt.score($0) } ?? "未公布")
                            RankBox(label: "级最高", value: paper.gradeMax.map { Fmt.score($0) } ?? "未公布")
                        }

                        let maxValue = max(max(paper.score ?? 0, paper.classAvg ?? 0), max(paper.gradeAvg ?? 0, max(paper.classMax ?? 0, 1)))
                        VStack(spacing: 7) {
                            CompareBar(title: "我的", value: paper.score, maxValue: maxValue, tint: HFTheme.accent)
                            if paper.classAvg != nil {
                                CompareBar(title: "班级均分", value: paper.classAvg, maxValue: maxValue, tint: HFTheme.green.opacity(0.8))
                            }
                            if paper.gradeAvg != nil {
                                CompareBar(title: "年级均分", value: paper.gradeAvg, maxValue: maxValue, tint: HFTheme.subtext)
                            }
                            if let classMax = paper.classMax {
                                CompareBar(title: "班最高", value: classMax, maxValue: maxValue, tint: HFTheme.accent.opacity(0.45))
                            }
                        }
                    }
                }

                SectionCard("位次与分差", subtitle: nil) {
                    VStack(spacing: 9) {
                        MetricRow(title: "与班均分差", value: gapText(paper.score, paper.classAvg), tint: gapColor(paper.score, paper.classAvg))
                        MetricRow(title: "与级均分差", value: gapText(paper.score, paper.gradeAvg), tint: gapColor(paper.score, paper.gradeAvg))
                        MetricRow(title: "班级人数", value: exam.classStuNum.map { String($0) } ?? "—")
                        MetricRow(title: "年级人数", value: exam.gradeStuNum.map { String($0) } ?? "—")
                    }
                }
            } else {
                EmptyHint(icon: "book", title: "没有科目数据", message: "这场考试还没有发布单科成绩。")
                    .hfCard()
            }
        }
    }

    private func gapText(_ mine: Double?, _ other: Double?) -> String {
        guard let mine, let other else { return "未公布" }
        let gap = mine - other
        return (gap >= 0 ? "+" : "") + Fmt.decimal(gap, digits: 1)
    }

    private func gapColor(_ mine: Double?, _ other: Double?) -> Color {
        guard let mine, let other else { return HFTheme.subtext }
        return mine >= other ? HFTheme.green : HFTheme.red
    }
}

// MARK: - 答题卡

struct PaperSection: View {

    let exam: Exam
    @EnvironmentObject private var app: AppState
    @State private var subject = ""
    @State private var viewer: ImageItem?

    private var papers: [PaperScore] {
        exam.sortedPapers.filter { !$0.paperId.isEmpty }
    }

    var body: some View {
        VStack(spacing: 14) {
            if app.isViewingOtherChild {
                EmptyHint(
                    icon: "lock",
                    title: "官方限制",
                    message: "答题卡与逐题作答仅学生本人可见，切换到其他孩子时不展示。"
                )
                .hfCard()
            } else {
                if !papers.isEmpty {
                    SubjectChips(items: papers.map { $0.subject }, selection: subject) { name in
                        subject = name
                    }
                }

                if app.answerLoading {
                    LoadingHint(text: "正在读取答题卡…")
                        .hfCard()
                } else if let error = app.answerError {
                    SectionCard("答题卡", subtitle: nil) {
                        VStack(spacing: 8) {
                            EmptyHint(icon: "exclamationmark.triangle", title: "读取失败", message: error)
                            Text("部分科目需要好分数会员，或官方未提供答题卡图片。")
                                .font(.system(size: 11))
                                .foregroundStyle(HFTheme.subtext)
                        }
                    }
                } else if let sheet = app.answerSheet {
                    if !sheet.pages.isEmpty {
                        SectionCard("答题卡原图", subtitle: "点击可放大查看") {
                            ScrollView(.horizontal, showsIndicators: true) {
                                HStack(spacing: 10) {
                                    ForEach(sheet.pages.indices, id: \.self) { index in
                                        let url = sheet.pages[index]
                                        Button {
                                            viewer = ImageItem(url: url)
                                        } label: {
                                            VStack(spacing: 5) {
                                                AsyncImage(url: URL(string: url)) { image in
                                                    image
                                                        .resizable()
                                                        .scaledToFit()
                                                        .frame(width: 260)
                                                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                                } placeholder: {
                                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                        .fill(HFTheme.cardAlt)
                                                        .frame(width: 260, height: 340)
                                                        .overlay(ProgressView().tint(HFTheme.accent))
                                                }
                                                Text("第 \(index + 1) 页")
                                                    .font(.system(size: 10))
                                                    .foregroundStyle(HFTheme.subtext)
                                            }
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }

                    if !sheet.questions.isEmpty {
                        SectionCard("逐题得分", subtitle: "共 \(sheet.questions.count) 题") {
                            VStack(spacing: 0) {
                                ForEach(sheet.questions) { question in
                                    HStack(spacing: 10) {
                                        Text(question.name)
                                            .font(.system(size: 12))
                                            .foregroundStyle(HFTheme.text)
                                            .lineLimit(1)
                                            .frame(width: 68, alignment: .leading)
                                        RateBar(rate: question.manfen > 0 ? question.score / question.manfen : 0, tint: HFTheme.accent)
                                        Text("\(Fmt.score(question.score)) / \(Fmt.score(question.manfen))")
                                            .font(.system(size: 11))
                                            .foregroundStyle(HFTheme.subtext)
                                            .monospacedDigit()
                                            .frame(width: 76, alignment: .trailing)
                                        if !question.myAnswer.isEmpty {
                                            Text(question.myAnswer)
                                                .font(.system(size: 10.5))
                                                .foregroundStyle(HFTheme.subtext)
                                                .lineLimit(1)
                                                .frame(width: 64, alignment: .trailing)
                                        }
                                    }
                                    .padding(.vertical, 7)
                                    Rectangle().fill(HFTheme.stroke.opacity(0.7)).frame(height: 1)
                                }
                            }
                        }
                    }

                    if sheet.pages.isEmpty && sheet.questions.isEmpty {
                        EmptyHint(icon: "doc.text.magnifyingglass", title: "官方未提供答题卡", message: "该科目可能只公布分数，不提供答题卡图片。")
                            .hfCard()
                    }
                } else {
                    EmptyHint(icon: "doc.text.magnifyingglass", title: "选择科目查看答题卡", message: "答题卡由官方提供，部分科目需要会员。")
                        .hfCard()
                }
            }
        }
        .onAppear {
            if subject.isEmpty { subject = papers.first?.subject ?? "" }
        }
        .task(id: subject) {
            guard !subject.isEmpty, !app.isViewingOtherChild else { return }
            await app.loadAnswer(subject)
        }
        .sheet(item: $viewer) { item in
            ImageViewer(url: item.url)
        }
    }
}

struct ImageItem: Identifiable {
    let id = UUID()
    let url: String
}

struct ImageViewer: View {

    let url: String
    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 1

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()

            ScrollView([.horizontal, .vertical]) {
                AsyncImage(url: URL(string: url)) { image in
                    image
                        .resizable()
                        .scaledToFit()
                        .scaleEffect(scale)
                        .frame(maxWidth: .infinity)
                } placeholder: {
                    ProgressView().tint(.white).padding(60)
                }
            }

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(16)
            }
            .buttonStyle(.plain)
        }
        .gesture(
            MagnificationGesture()
                .onChanged { value in
                    scale = max(1, min(4, value))
                }
        )
#if os(macOS)
        .frame(minWidth: 720, minHeight: 560)
#endif
    }
}

// MARK: - 错题

struct WrongSection: View {

    let exam: Exam
    @EnvironmentObject private var app: AppState

    var body: some View {
        VStack(spacing: 14) {
            if app.isViewingOtherChild {
                EmptyHint(icon: "lock", title: "官方限制", message: "错题本仅学生本人可见。")
                    .hfCard()
            } else {
                if app.wrongLoading && app.wrongSubjects.isEmpty {
                    LoadingHint(text: "正在读取错题…").hfCard()
                } else if app.wrongSubjects.isEmpty {
                    EmptyHint(icon: "checkmark.seal", title: "没有错题记录", message: "这场考试没有可整理的错题，或官方未开放错题本。")
                        .hfCard()
                } else {
                    SubjectChips(items: app.wrongSubjects.map { $0.subject }, selection: app.wrongSubject) { name in
                        Task { await app.loadWrongItems(name) }
                    }

                    ForEach(app.wrongSubjects) { item in
                        if item.subject == app.wrongSubject {
                            SectionCard("\(item.subject) · 错题 \(item.noReview) 道", subtitle: nil) {
                                if app.wrongLoading {
                                    LoadingHint(text: "正在读取题目…")
                                } else if app.wrongItems.isEmpty {
                                    EmptyHint(icon: "tray", title: "暂无题目", message: "该科目没有可展示的错题。")
                                } else {
                                    VStack(spacing: 9) {
                                        ForEach(app.wrongItems) { wrong in
                                            WrongItemRow(item: wrong)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .task { await app.loadWrongSubjects() }
    }
}

struct WrongItemRow: View {

    let item: WrongItem

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(item.name)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(HFTheme.text)
                Spacer()
                Text("\(Fmt.score(item.myScore)) / \(Fmt.score(item.manfen))")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(HFTheme.accent)
                    .monospacedDigit()
            }
            if !item.myAnswer.isEmpty {
                Text("我的作答：\(item.myAnswer)")
                    .font(.system(size: 11))
                    .foregroundStyle(HFTheme.subtext)
                    .lineLimit(2)
            }
            if !item.answer.isEmpty {
                Text("正确答案：\(item.answer)")
                    .font(.system(size: 11))
                    .foregroundStyle(HFTheme.green)
                    .lineLimit(2)
            }
            if !item.knowledges.isEmpty {
                HStack(spacing: 5) {
                    ForEach(item.knowledges.prefix(4), id: \.self) { knowledge in
                        TagPill(text: knowledge, color: HFTheme.subtext)
                    }
                }
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(HFTheme.cardAlt)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}

// MARK: - 分析建议

struct AnalysisSection: View {

    let exam: Exam
    @EnvironmentObject private var app: AppState

    var body: some View {
        VStack(spacing: 14) {
            if !app.defeatSubjects.isEmpty {
                SectionCard("各科击败率", subtitle: "官方数据 · 超过年级 / 班级百分之多少的同学") {
                    VStack(spacing: 10) {
                        ForEach(app.defeatSubjects) { item in
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text(item.subject)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(HFTheme.text)
                                    Spacer()
                                    Text(defeatText(item))
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(HFTheme.subtext)
                                }
                                RateBar(rate: (item.gradeDefeat ?? 0) / 100, tint: HFTheme.accent)
                            }
                        }
                    }
                }
            }

            SectionCard("学习建议", subtitle: "根据本场公开数据本地生成") {
                VStack(spacing: 10) {
                    ForEach(Advice.build(exam: exam, user: app.user)) { advice in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: advice.icon)
                                .font(.system(size: 13))
                                .foregroundStyle(toneColor(advice.tone))
                                .frame(width: 20, height: 20)
                                .background(toneColor(advice.tone).opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                            VStack(alignment: .leading, spacing: 3) {
                                Text(advice.title)
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(HFTheme.text)
                                Text(advice.detail)
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(HFTheme.subtext)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(HFTheme.cardAlt)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                }
            }

            Text("以上建议由本机根据公开分数、均分与排名计算，不代表官方结论。")
                .font(.system(size: 10))
                .foregroundStyle(HFTheme.subtext.opacity(0.75))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task { await app.loadDefeat() }
    }

    private func defeatText(_ item: DefeatSubject) -> String {
        var parts: [String] = []
        if let grade = item.gradeDefeat { parts.append("年级 \(Int(grade.rounded()))%") }
        if let cls = item.classDefeat { parts.append("班级 \(Int(cls.rounded()))%") }
        return parts.isEmpty ? "—" : parts.joined(separator: " · ")
    }

    private func toneColor(_ tone: Advice.Tone) -> Color {
        switch tone {
        case .good: return HFTheme.green
        case .warn: return HFTheme.red
        case .info: return HFTheme.accent
        }
    }
}
