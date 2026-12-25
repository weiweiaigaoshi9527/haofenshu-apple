import SwiftUI
import UniformTypeIdentifiers

struct RankView: View {

    @EnvironmentObject private var app: AppState

    @State private var examId = ""
    @State private var mode = 0
    @State private var search = ""
    @State private var showExporter = false
    @State private var exportDoc = CSVDocument()
    @State private var exportName = "年段排名"

    private var selectedExam: Exam? {
        if let match = app.exams.first(where: { $0.examId == examId }) { return match }
        return app.exams.first
    }

    private var visibleResult: GradeRankResult? {
        guard let exam = selectedExam, app.rankExamId == exam.examId else { return nil }
        return app.rankResult
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                pickerCard
                content
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
            .frame(maxWidth: 1080)
            .frame(maxWidth: .infinity)
        }
        .background(HFTheme.bg)
#if os(iOS)
        .navigationTitle("全校排名")
        .navigationBarTitleDisplayMode(.inline)
#endif
        .task {
            if examId.isEmpty { examId = app.exams.first?.examId ?? "" }
            if app.exams.isEmpty { await app.loadExams() }
        }
        .fileExporter(
            isPresented: $showExporter,
            document: exportDoc,
            contentType: .commaSeparatedText,
            defaultFilename: exportName
        ) { _ in }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("全校排名")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(HFTheme.text)
            Text("按班级逐个读取全年级成绩，生成总分榜与班级均分榜")
                .font(.system(size: 11.5))
                .foregroundStyle(HFTheme.subtext)
        }
    }

    // MARK: 考试选择

    private var pickerCard: some View {
        SectionCard("考试", subtitle: nil) {
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 10) {
                    Menu {
                        ForEach(app.exams.prefix(30)) { exam in
                            Button {
                                examId = exam.examId
                                app.clearRank()
                            } label: {
                                Text("\(exam.name) · \(Fmt.dateShort(exam.time))")
                            }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "calendar")
                                .font(.system(size: 11))
                                .foregroundStyle(HFTheme.accent)
                            Text(selectedExam?.name ?? "暂无可选考试")
                                .font(.system(size: 12.5))
                                .foregroundStyle(HFTheme.text)
                                .lineLimit(1)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(HFTheme.subtext)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(HFTheme.cardAlt)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
#if os(macOS)
                    .menuStyle(.borderlessButton)
#endif
                    .disabled(app.exams.isEmpty)
                }

                if let exam = selectedExam {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("共 \(app.totalExams) 场考试，当前选择：\(Fmt.dateShort(exam.time))")
                                .font(.system(size: 10.5))
                                .foregroundStyle(HFTheme.subtext)
                            Text("年级人数 \(exam.gradeStuNum.map { String($0) } ?? "未知") · 班级人数 \(exam.classStuNum.map { String($0) } ?? "未知")")
                                .font(.system(size: 10.5))
                                .foregroundStyle(HFTheme.subtext)
                        }
                        Spacer()
                        if app.rankFetching {
                            HStack(spacing: 7) {
                                ProgressView().controlSize(.small).tint(HFTheme.accent)
                                Text("抓取中…").font(.system(size: 11.5)).foregroundStyle(HFTheme.subtext)
                            }
                        } else if visibleResult != nil {
                            Button {
                                exportRank()
                            } label: {
                                Label("导出排名", systemImage: "square.and.arrow.up")
                                    .font(.system(size: 11.5))
                            }
                            .buttonStyle(.bordered)
                        } else {
                            Button {
                                Task { await app.startRankFetch(for: exam) }
                            } label: {
                                Label("开始抓取", systemImage: "arrow.down.circle")
                                    .font(.system(size: 11.5))
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(HFTheme.accent)
                        }
                    }
                }
            }
        }
    }

    // MARK: 内容

    @ViewBuilder
    private var content: some View {
        if app.isViewingOtherChild {
            EmptyHint(
                icon: "lock",
                title: "官方限制",
                message: "排名与均分只对账号本人开放，切换到其他孩子时不支持抓取。"
            )
            .hfCard()
        } else if app.rankFetching {
            SectionCard("正在抓取全年级成绩", subtitle: "请保持应用在前台") {
                VStack(alignment: .leading, spacing: 10) {
                    ProgressView(
                        value: Double(min(app.rankProgress, app.rankTotal)),
                        total: Double(max(app.rankTotal, 1))
                    )
                    .tint(HFTheme.accent)
                    HStack {
                        Text("已读取 \(app.rankProgress) / \(app.rankTotal)")
                            .font(.system(size: 11.5))
                            .foregroundStyle(HFTheme.subtext)
                            .monospacedDigit()
                        Spacer()
                        Text("先取班级名单，再逐人查分")
                            .font(.system(size: 10.5))
                            .foregroundStyle(HFTheme.subtext.opacity(0.8))
                    }
                }
            }
        } else if let error = app.rankError, !error.isEmpty, visibleResult == nil {
            SectionCard("抓取失败", subtitle: nil) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(error)
                        .font(.system(size: 12))
                        .foregroundStyle(HFTheme.red)
                    if let exam = selectedExam {
                        Button("重试") {
                            Task { await app.startRankFetch(for: exam) }
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        } else if let result = visibleResult {
            summary(result)
            modePicker

            if mode == 0 {
                studentBoard(result)
            } else {
                classBoard(result)
            }
        } else {
            SectionCard("关于全校排名", subtitle: nil) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("好分数没有一次性返回全年级排名的接口。这里会先取班级列表，再逐个读取每个班的学生名单和分数，最后在本机排序，生成总分榜。")
                        .font(.system(size: 12))
                        .foregroundStyle(HFTheme.subtext)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("一个年级通常有 10–16 个班、600–800 人，整个过程约需 30–90 秒，会产生较多请求。")
                        .font(.system(size: 12))
                        .foregroundStyle(HFTheme.subtext)
                        .fixedSize(horizontal: false, vertical: true)
                    if let exam = selectedExam {
                        Button {
                            Task { await app.startRankFetch(for: exam) }
                        } label: {
                            Label("开始抓取全年级成绩", systemImage: "arrow.down.circle")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(HFTheme.accent)
                        .padding(.top, 2)
                    } else {
                        Text("请先刷新成绩列表。")
                            .font(.system(size: 11.5))
                            .foregroundStyle(HFTheme.subtext)
                    }
                }
            }
        }
    }

    private func summary(_ result: GradeRankResult) -> some View {
#if os(macOS)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)
#else
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 2)
#endif
        return LazyVGrid(columns: columns, spacing: 10) {
            StatCard(title: "参考人数", value: "\(result.scored.count)", tint: HFTheme.text)
            StatCard(title: "年级均分", value: Fmt.decimal(result.gradeAvg), tint: HFTheme.text)
            StatCard(title: "最高分", value: Fmt.score(result.gradeMax), tint: HFTheme.accent)
            StatCard(
                title: "我的排名",
                value: myRankText(result),
                tint: HFTheme.accent
            )
        }
    }

    private func myRankText(_ result: GradeRankResult) -> String {
        if let rank = result.myRow?.rank { return "第 \(rank) 名" }
        return "—"
    }

    private var modePicker: some View {
        HStack(spacing: 5) {
            ForEach(0..<2, id: \.self) { index in
                Button {
                    mode = index
                } label: {
                    Text(index == 0 ? "总分榜" : "班级均分榜")
                        .font(.system(size: 12, weight: mode == index ? .semibold : .regular))
                        .foregroundStyle(mode == index ? HFTheme.accent : HFTheme.subtext)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(mode == index ? HFTheme.accentSoft : Color.clear)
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

    // MARK: 总分榜

    private func studentBoard(_ result: GradeRankResult) -> some View {
        let keyword = search.trimmed
        let rows = result.scored.filter {
            keyword.isEmpty || $0.name.localizedCaseInsensitiveContains(keyword) || $0.className.localizedCaseInsensitiveContains(keyword)
        }
        return SectionCard("总分榜", subtitle: "共 \(result.scored.count) 人 · 同分并列") {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundStyle(HFTheme.subtext)
                    TextField("", text: $search, prompt: Text("搜索姓名 / 班级").foregroundStyle(HFTheme.subtext.opacity(0.7)))
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundStyle(HFTheme.text)
                    if !search.isEmpty {
                        Button { search = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(HFTheme.subtext)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(HFTheme.cardAlt)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                HStack(spacing: 8) {
                    Text("名次").frame(width: 44, alignment: .trailing)
                    Text("姓名").frame(maxWidth: .infinity, alignment: .leading)
                    Text("班级").frame(width: 58, alignment: .leading)
                    Text("总分").frame(width: 64, alignment: .trailing)
                }
                .font(.system(size: 10))
                .foregroundStyle(HFTheme.subtext)
                .padding(.top, 2)

                ForEach(rows) { row in
                    HStack(spacing: 8) {
                        Text(row.rank.map { String($0) } ?? "—")
                            .font(.system(size: 12, weight: (row.rank ?? 99) <= 3 ? .bold : .regular, design: .rounded))
                            .foregroundStyle((row.rank ?? 99) <= 3 ? HFTheme.accent : HFTheme.subtext)
                            .monospacedDigit()
                            .frame(width: 44, alignment: .trailing)
                        Text(row.name)
                            .font(.system(size: 12, weight: row.isMe ? .semibold : .regular))
                            .foregroundStyle(HFTheme.text)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(row.className)
                            .font(.system(size: 10.5))
                            .foregroundStyle(HFTheme.subtext)
                            .lineLimit(1)
                            .frame(width: 58, alignment: .leading)
                        Text(Fmt.score(row.total))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(HFTheme.text)
                            .monospacedDigit()
                            .frame(width: 64, alignment: .trailing)
                    }
                    .padding(.vertical, 6)
                    .padding(.horizontal, 6)
                    .background(row.isMe ? HFTheme.accentSoft : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }

                if !result.absent.isEmpty {
                    Text("另有 \(result.absent.count) 人缺考或没有总分，未计入排名。")
                        .font(.system(size: 10))
                        .foregroundStyle(HFTheme.subtext.opacity(0.8))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 2)
                }
            }
        }
    }

    // MARK: 班级均分榜

    private func classBoard(_ result: GradeRankResult) -> some View {
        SectionCard("班级均分榜", subtitle: "按总分平均分排序") {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text("名次").frame(width: 40, alignment: .trailing)
                    Text("班级").frame(maxWidth: .infinity, alignment: .leading)
                    Text("人数").frame(width: 44, alignment: .trailing)
                    Text("均分").frame(width: 62, alignment: .trailing)
                    Text("最高").frame(width: 58, alignment: .trailing)
                    Text("最低").frame(width: 58, alignment: .trailing)
                }
                .font(.system(size: 10))
                .foregroundStyle(HFTheme.subtext)
                .padding(.vertical, 7)

                Rectangle().fill(HFTheme.stroke).frame(height: 1)

                ForEach(result.classStats) { stat in
                    HStack(spacing: 8) {
                        Text("\(stat.rank)")
                            .font(.system(size: 11.5, weight: stat.rank <= 3 ? .bold : .regular, design: .rounded))
                            .foregroundStyle(stat.rank <= 3 ? HFTheme.accent : HFTheme.subtext)
                            .frame(width: 40, alignment: .trailing)
                        Text(stat.className)
                            .font(.system(size: 12))
                            .foregroundStyle(HFTheme.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("\(stat.count)")
                            .font(.system(size: 11))
                            .foregroundStyle(HFTheme.subtext)
                            .frame(width: 44, alignment: .trailing)
                        Text(Fmt.decimal(stat.avg))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(HFTheme.text)
                            .monospacedDigit()
                            .frame(width: 62, alignment: .trailing)
                        Text(Fmt.score(stat.maxScore))
                            .font(.system(size: 10.5))
                            .foregroundStyle(HFTheme.subtext)
                            .frame(width: 58, alignment: .trailing)
                        Text(Fmt.score(stat.minScore))
                            .font(.system(size: 10.5))
                            .foregroundStyle(HFTheme.subtext)
                            .frame(width: 58, alignment: .trailing)
                    }
                    .padding(.vertical, 8)
                    Rectangle().fill(HFTheme.stroke.opacity(0.7)).frame(height: 1)
                }
            }
        }
    }

    private func exportRank() {
        guard let result = visibleResult, let exam = selectedExam else { return }
        exportDoc = CSVDocument(text: Exporter.rankCSV(result, exam: exam))
        exportName = "年段排名-\(exam.name)"
        showExporter = true
    }
}
