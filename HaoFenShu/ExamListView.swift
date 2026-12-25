import SwiftUI

struct ExamListView: View {

    @EnvironmentObject private var app: AppState
    @State private var search = ""
    @State private var showChildren = false

#if os(macOS)
    private let statColumns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)
#else
    private let statColumns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 2)
#endif

    private var filtered: [Exam] {
        let keyword = search.trimmed
        guard !keyword.isEmpty else { return app.exams }
        return app.exams.filter {
            $0.name.localizedCaseInsensitiveContains(keyword) || $0.typeName.localizedCaseInsensitiveContains(keyword)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                stats
                searchBar

                if filtered.isEmpty {
                    EmptyHint(
                        icon: "tray",
                        title: app.exams.isEmpty ? "还没有考试成绩" : "没有匹配的考试",
                        message: app.exams.isEmpty ? "考试发布后会自动出现在这里，下拉可刷新。" : "换一个关键词试试。"
                    )
                    .hfCard()
                } else {
                    LazyVStack(spacing: 9) {
                        ForEach(filtered) { exam in
                            examLink(exam)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
            .frame(maxWidth: 1120)
            .frame(maxWidth: .infinity)
        }
        .background(HFTheme.bg)
#if os(iOS)
        .navigationTitle(app.user?.displayName ?? "我的成绩")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await app.loadExams(showError: true) }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task { await app.loadChildren() }
                    showChildren = true
                } label: {
                    Image(systemName: "person.2")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task { await app.loadExams(showError: true) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
            }
        }
        .navigationDestination(for: Exam.self) { exam in
            ExamDetailView(exam: exam)
        }
#endif
        .task {
            if app.exams.isEmpty { await app.loadExams() }
        }
        .sheet(isPresented: $showChildren) {
            ChildPickerView()
                .environmentObject(app)
        }
    }

    // MARK: 头部

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 5) {
                Text("我的成绩")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(HFTheme.text)
                HStack(spacing: 7) {
                    if let user = app.user {
                        Text(user.displayName)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(HFTheme.accent)
                        if !user.subtitle.isEmpty {
                            Text(user.subtitle)
                                .font(.system(size: 11.5))
                                .foregroundStyle(HFTheme.subtext)
                        }
                    }
                    Text("共 \(max(app.totalExams, app.exams.count)) 场考试")
                        .font(.system(size: 11.5))
                        .foregroundStyle(HFTheme.subtext)
                }
            }
            Spacer(minLength: 8)

#if os(macOS)
            HStack(spacing: 8) {
                Button {
                    Task { await app.loadChildren() }
                    showChildren = true
                } label: {
                    Label("切换孩子", systemImage: "person.2")
                        .font(.system(size: 12))
                }
                .buttonStyle(.bordered)

                Button {
                    Task { await app.loadExams(showError: true) }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                        .font(.system(size: 12))
                }
                .buttonStyle(.bordered)
            }
#endif
        }
    }

    // MARK: 概览卡

    private var stats: some View {
        LazyVGrid(columns: statColumns, spacing: 12) {
            latestCard
            trendCard
            bestCard
            weakCard
        }
    }

    private var latestCard: some View {
        let exam = app.exams.first
        return StatCard(
            title: "最新总分",
            value: Fmt.score(exam?.score),
            unit: exam?.manfen.map { Fmt.score($0) },
            sub: exam.map { "\($0.name)\n\(Fmt.dateShort($0.time))" },
            tint: HFTheme.accent
        )
    }

    private var trendCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("成绩走势")
                .font(.system(size: 11.5))
                .foregroundStyle(HFTheme.subtext)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(app.trendPoints.count)")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(HFTheme.text)
                    .monospacedDigit()
                Text("场")
                    .font(.system(size: 11.5))
                    .foregroundStyle(HFTheme.subtext)
            }
            MiniBars(rates: Array(app.trendPoints.suffix(10).compactMap { $0.rate }))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hfCard(padding: 14)
    }

    private var bestCard: some View {
        let paper = bestPaper
        return StatCard(
            title: "最强科目",
            value: paper?.subject ?? "—",
            unit: nil,
            sub: paper.map { "\(Fmt.score($0.score, manfen: $0.manfen)) · 得分率 \(Fmt.percent($0.rate))" } ?? "暂无科目数据",
            tint: HFTheme.green
        )
    }

    private var weakCard: some View {
        let paper = weakPaper
        return StatCard(
            title: "待提升科目",
            value: paper?.subject ?? "—",
            unit: nil,
            sub: paper.map { "\(Fmt.score($0.score, manfen: $0.manfen)) · 得分率 \(Fmt.percent($0.rate))" } ?? "暂无科目数据",
            tint: HFTheme.red
        )
    }

    private var bestPaper: PaperScore? {
        let papers = (app.exams.first?.papers ?? []).filter { $0.rate != nil }
        return papers.max { ($0.rate ?? 0) < ($1.rate ?? 0) }
    }

    private var weakPaper: PaperScore? {
        let papers = (app.exams.first?.papers ?? []).filter { $0.rate != nil }
        return papers.min { ($0.rate ?? 0) < ($1.rate ?? 0) }
    }

    // MARK: 搜索

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12))
                .foregroundStyle(HFTheme.subtext)
            TextField("", text: $search, prompt: Text("搜索考试名称 / 类型").foregroundStyle(HFTheme.subtext.opacity(0.7)))
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
                .foregroundStyle(HFTheme.text)
            if !search.isEmpty {
                Button {
                    search = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(HFTheme.subtext)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(HFTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(HFTheme.stroke, lineWidth: 1)
        )
        .frame(maxWidth: 420)
    }

    // MARK: 行

    @ViewBuilder
    private func examLink(_ exam: Exam) -> some View {
#if os(iOS)
        NavigationLink(value: exam) {
            ExamRow(exam: exam)
        }
        .buttonStyle(.plain)
#else
        Button {
            app.openExam(exam)
        } label: {
            ExamRow(exam: exam)
        }
        .buttonStyle(.plain)
#endif
    }
}

// MARK: - 考试行

struct ExamRow: View {

    let exam: Exam

    private var monthDay: (month: String, day: String) {
        Fmt.monthDay(exam.time)
    }

    var body: some View {
        HStack(spacing: 13) {
            VStack(spacing: 1) {
                Text(monthDay.month)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(HFTheme.accent)
                Text(monthDay.day)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(HFTheme.text)
            }
            .frame(width: 42, height: 44)
            .background(HFTheme.cardAlt)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 5) {
                Text(exam.name)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(HFTheme.text)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                HStack(spacing: 7) {
                    Text(Fmt.dateShort(exam.time))
                        .font(.system(size: 10.5))
                        .foregroundStyle(HFTheme.subtext)
                    TagPill(text: exam.typeName, color: HFTheme.subtext)
                    if exam.isPartial {
                        TagPill(text: "部分科目已发布", color: HFTheme.accent)
                    }
                }

#if os(iOS)
                HStack(spacing: 10) {
                    rankInline("班级", exam.classRank)
                    rankInline("年级", exam.gradeRank)
                }
#endif
            }

            Spacer(minLength: 6)

            VStack(alignment: .trailing, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text(Fmt.score(exam.score))
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(HFTheme.accent)
                        .monospacedDigit()
                    if let manfen = exam.manfen {
                        Text("/" + Fmt.score(manfen))
                            .font(.system(size: 10.5))
                            .foregroundStyle(HFTheme.subtext)
                    }
                }
                Text("总分")
                    .font(.system(size: 9.5))
                    .foregroundStyle(HFTheme.subtext)
            }
            .frame(minWidth: 66, alignment: .trailing)

#if os(macOS)
            VStack(alignment: .leading, spacing: 4) {
                rankLine("班级", exam.classRank)
                rankLine("年级", exam.gradeRank)
            }
            .frame(width: 78, alignment: .leading)
            .padding(.leading, 10)
            .overlay(
                Rectangle()
                    .fill(HFTheme.stroke)
                    .frame(width: 1)
                    .padding(.vertical, 4),
                alignment: .leading
            )
#endif

            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(HFTheme.subtext.opacity(0.55))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(HFTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: HFTheme.corner, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: HFTheme.corner, style: .continuous)
                .stroke(HFTheme.stroke, lineWidth: 1)
        )
        .contentShape(Rectangle())
    }

    private func rankLine(_ label: String, _ value: String?) -> some View {
        HStack(spacing: 5) {
            Text(label)
                .font(.system(size: 9.5))
                .foregroundStyle(HFTheme.subtext)
            Spacer(minLength: 0)
            Text(Fmt.rankShort(value))
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(value == nil ? HFTheme.subtext.opacity(0.7) : HFTheme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private func rankInline(_ label: String, _ value: String?) -> some View {
        HStack(spacing: 3) {
            Text(label)
                .font(.system(size: 9.5))
                .foregroundStyle(HFTheme.subtext)
            Text(Fmt.rankShort(value))
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(value == nil ? HFTheme.subtext.opacity(0.7) : HFTheme.text)
        }
    }
}
