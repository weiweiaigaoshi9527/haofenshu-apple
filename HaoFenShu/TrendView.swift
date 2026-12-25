import SwiftUI
import Charts

struct TrendView: View {

    @EnvironmentObject private var app: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                totalCard
                subjectCard
                recentCard
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
            .frame(maxWidth: 1080)
            .frame(maxWidth: .infinity)
        }
        .background(HFTheme.bg)
#if os(iOS)
        .navigationTitle("成绩趋势")
        .navigationBarTitleDisplayMode(.inline)
#endif
        .task { await app.prepareTrend() }
    }

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 5) {
                Text("成绩趋势")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(HFTheme.text)
                Text("最近 \(app.trendPoints.count) 场考试的总分与单科走势")
                    .font(.system(size: 11.5))
                    .foregroundStyle(HFTheme.subtext)
            }
            Spacer()
#if os(macOS)
            Button {
                Task {
                    await app.loadExams(showError: true)
                    await app.prepareTrend()
                }
            } label: {
                Label("刷新", systemImage: "arrow.clockwise")
                    .font(.system(size: 12))
            }
            .buttonStyle(.bordered)
#endif
        }
    }

    // MARK: 总分

    private var totalCard: some View {
        SectionCard("总分走势", subtitle: app.trendPoints.isEmpty ? nil : "共 \(app.trendPoints.count) 场") {
            if app.trendPoints.count < 2 {
                EmptyHint(icon: "chart.line.uptrend.xyaxis", title: "考试还不够多", message: "至少要有两场考试的分数才能画出走势。")
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    scoreChart(app.trendPoints, tint: HFTheme.accent)
                    HStack {
                        Text(Fmt.dateShort(app.trendPoints.first?.date))
                        Spacer()
                        Text(Fmt.dateShort(app.trendPoints.last?.date))
                    }
                    .font(.system(size: 10))
                    .foregroundStyle(HFTheme.subtext)

                    statGrid([
                        ("最新", Fmt.score(app.trendPoints.last?.score), HFTheme.text),
                        ("最高", Fmt.score(app.trendPoints.map { $0.score }.max()), HFTheme.text),
                        ("平均", Fmt.decimal(avgScore(app.trendPoints)), HFTheme.text),
                        ("环比", deltaText(lastDelta), deltaColor(lastDelta))
                    ])
                }
            }
        }
    }

    // MARK: 单科

    private var subjectCard: some View {
        SectionCard("单科走势", subtitle: app.trendSubject.isEmpty ? nil : app.trendSubject) {
            if app.subjectNames.isEmpty {
                EmptyHint(icon: "book", title: "还没有科目数据", message: "先打开一场考试的详情，再回来看单科走势。")
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    SubjectChips(items: app.subjectNames, selection: app.trendSubject) { name in
                        Task { await app.loadSubjectTrend(name) }
                    }

                    if app.trendLoading {
                        LoadingHint(text: "正在整理各场考试的单科成绩…")
                    } else if app.subjectTrend.count < 2 {
                        EmptyHint(icon: "chart.bar", title: "该科数据不足", message: "只有一场考试的分数，暂时画不出走势。")
                    } else {
                        scoreChart(app.subjectTrend, tint: HFTheme.accent)
                        HStack {
                            Text(Fmt.dateShort(app.subjectTrend.first?.date))
                            Spacer()
                            Text(Fmt.dateShort(app.subjectTrend.last?.date))
                        }
                        .font(.system(size: 10))
                        .foregroundStyle(HFTheme.subtext)

                        statGrid([
                            ("最新", Fmt.score(app.subjectTrend.last?.score), HFTheme.text),
                            ("最高", Fmt.score(app.subjectTrend.map { $0.score }.max()), HFTheme.text),
                            ("平均", Fmt.decimal(avgScore(app.subjectTrend)), HFTheme.text),
                            ("环比", deltaText(subjectDelta), deltaColor(subjectDelta))
                        ])
                    }
                }
            }
        }
    }

    // MARK: 明细

    private var recentCard: some View {
        SectionCard("历次成绩", subtitle: "从新到旧") {
            if app.trendPoints.isEmpty {
                EmptyHint(icon: "tray", title: "暂无成绩", message: "成绩发布后会出现在这里。")
            } else {
                VStack(spacing: 0) {
                    ForEach(recentRows.indices, id: \.self) { index in
                        let row = recentRows[index]
                        HStack(spacing: 10) {
                            Text(Fmt.dateShort(row.point.date))
                                .font(.system(size: 10.5))
                                .foregroundStyle(HFTheme.subtext)
                                .frame(width: 74, alignment: .leading)
                            Text(row.point.name)
                                .font(.system(size: 12))
                                .foregroundStyle(HFTheme.text)
                                .lineLimit(1)
                            Spacer(minLength: 8)
                            Text(deltaText(row.delta))
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(deltaColor(row.delta))
                                .frame(width: 52, alignment: .trailing)
                            Text(Fmt.score(row.point.score))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(HFTheme.accent)
                                .monospacedDigit()
                                .frame(width: 54, alignment: .trailing)
                        }
                        .padding(.vertical, 8)
                        Rectangle().fill(HFTheme.stroke.opacity(0.7)).frame(height: 1)
                    }
                }
            }
        }
    }

    private var recentRows: [(point: TrendPoint, delta: Double?)] {
        let sorted = app.trendPoints
        var rows: [(point: TrendPoint, delta: Double?)] = []
        for (index, point) in sorted.enumerated() {
            let previous = index > 0 ? sorted[index - 1].score : nil
            rows.append((point: point, delta: previous.map { point.score - $0 }))
        }
        return Array(rows.reversed())
    }

    private var lastDelta: Double? {
        guard app.trendPoints.count >= 2 else { return nil }
        return app.trendPoints[app.trendPoints.count - 1].score - app.trendPoints[app.trendPoints.count - 2].score
    }

    private var subjectDelta: Double? {
        guard app.subjectTrend.count >= 2 else { return nil }
        return app.subjectTrend[app.subjectTrend.count - 1].score - app.subjectTrend[app.subjectTrend.count - 2].score
    }

    private func avgScore(_ points: [TrendPoint]) -> Double? {
        guard !points.isEmpty else { return nil }
        return points.reduce(0) { $0 + $1.score } / Double(points.count)
    }

    private func deltaText(_ value: Double?) -> String {
        guard let value else { return "—" }
        let text = Fmt.decimal(abs(value), digits: 1)
        if abs(value) < 0.05 { return "持平" }
        return (value > 0 ? "+" : "−") + text
    }

    private func deltaColor(_ value: Double?) -> Color {
        guard let value else { return HFTheme.subtext }
        if abs(value) < 0.05 { return HFTheme.subtext }
        return value > 0 ? HFTheme.green : HFTheme.red
    }

    // MARK: 图表

    private func scoreChart(_ points: [TrendPoint], tint: Color) -> some View {
        Chart(points) { point in
            AreaMark(
                x: .value("考试", point.date),
                y: .value("分数", point.score)
            )
            .foregroundStyle(
                LinearGradient(
                    colors: [tint.opacity(0.30), tint.opacity(0.02)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .interpolationMethod(.catmullRom)

            LineMark(
                x: .value("考试", point.date),
                y: .value("分数", point.score)
            )
            .foregroundStyle(tint)
            .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            .interpolationMethod(.catmullRom)

            PointMark(
                x: .value("考试", point.date),
                y: .value("分数", point.score)
            )
            .foregroundStyle(tint)
            .symbolSize(26)
        }
        .frame(height: 200)
        .chartXAxis(.hidden)
        .chartYScale(domain: yDomain(points))
    }

    private func yDomain(_ points: [TrendPoint]) -> ClosedRange<Double> {
        let scores = points.map { $0.score }
        guard let minScore = scores.min(), let maxScore = scores.max() else {
            return 0 ... 100
        }
        let padding = max((maxScore - minScore) * 0.3, 15)
        return max(0, minScore - padding) ... (maxScore + padding)
    }

    private func statGrid(_ items: [(String, String, Color?)]) -> some View {
#if os(macOS)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: items.count)
#else
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 2)
#endif
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                VStack(spacing: 3) {
                    Text(item.0)
                        .font(.system(size: 10))
                        .foregroundStyle(HFTheme.subtext)
                    Text(item.1)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(item.2 ?? HFTheme.text)
                        .monospacedDigit()
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(HFTheme.cardAlt)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
        }
    }
}
