import PainelKit
import SwiftUI

enum GallerySection: String, CaseIterable {
    case metrics, periods, controls, status, charts
}

/// Every widget on one page: the health board, the status board and the charts.
/// It is a plain stack (no scroll view) so it renders offscreen too.
struct GalleryPage: View {
    @Binding var dark: Bool
    var sections: [GallerySection] = GallerySection.allCases
    var snapshot = false
    @State private var pick: Int?
    @State private var range = 1
    @State private var alerts = true
    @State private var maintenance = false
    @State private var autoDeploy = true
    @State private var night = false

    private var theme: PainelTheme { dark ? .dark : .light }
    private let u: CGFloat = 14

    var body: some View {
        VStack(alignment: .leading, spacing: u * 2.2) {
            topBar
            if sections.contains(.metrics) { metrics }
            if sections.contains(.periods) { periods }
            if sections.contains(.controls) { controls }
            if sections.contains(.status) { status }
            if sections.contains(.charts) { charts }
        }
        .padding(u * 2)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(theme.colors.background)
        .painelTheme(theme)
        .painelUnit(u)
        .environment(\.colorScheme, dark ? .dark : .light)
        .foregroundStyle(theme.colors.text)
        .font(theme.number(u, 1))
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("PainelKit").font(theme.font(u, 1.9, .semibold)).foregroundStyle(theme.colors.strong)
                Text("Widgets e gráficos genéricos em SwiftUI, na linguagem do painel de observabilidade")
                    .foregroundStyle(theme.colors.muted)
            }
            Spacer()
            ThemeSwitch(dark: $dark)
        }
    }

    private func sectionTitle(_ title: String, _ note: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: u * 0.6) {
            Text(title).font(theme.font(u, 1.3, .semibold)).foregroundStyle(theme.colors.strong).fixedSize()
            Text(note).font(theme.captionFont(u)).foregroundStyle(theme.colors.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Metrics

    private var metrics: some View {
        VStack(alignment: .leading, spacing: u) {
            sectionTitle("Métricas", "PainelMetricCard · PainelAreaTrend · PainelBarSeries · PainelBreakdown · PainelTimelineStrip · PainelRingStats · PainelArcGauge")
            VStack(spacing: u * 0.9) {
                PainelFlowGrid(minColumnWidth: 220, maxColumns: 4, spacing: u * 0.9, minRowHeight: 96) {
                    PainelMetricCard(icon: "arrow.left.arrow.right", title: "Requisições", meta: "por minuto", value: "2,41", unit: "mil") {
                        PainelCornerMetric("ontem", value: "2,18")
                    } content: {
                        EmptyView()
                    }
                    PainelMetricCard(icon: "dollarsign.circle", title: "Receita do mês", meta: "dez", value: "R$ 312,4", unit: "mil") {
                        PainelCornerMetric("meta", value: "R$ 400")
                    } content: {
                        EmptyView()
                    }
                    PainelMetricCard(icon: "exclamationmark.bubble", title: "Erros 5xx", meta: "última hora", value: "4,1", unit: "%",
                                     status: .warn) {
                        PainelCornerMetric("limite", value: "2%")
                    } content: {
                        EmptyView()
                    }
                    PainelMetricCard(icon: "tray.full", title: "Fila de jobs", meta: "agora", value: "1.284", unit: "itens",
                                     status: .crit) {
                        PainelCornerMetric("há 1 h", value: "96")
                    } content: {
                        EmptyView()
                    }
                }
            }
            VStack(spacing: u * 0.9) {
                PainelFlowGrid(minColumnWidth: 320, maxColumns: 6, spacing: u * 0.9, minRowHeight: 300) {
                    PainelMetricCard(icon: "chart.xyaxis.line", title: "Requisições por minuto", meta: "hoje", value: "2,41", unit: "mil/min") {
                        PainelCornerMetric("pico", value: "3,9 mil")
                    } content: {
                        PainelAreaTrend(Sample.requests, label: "Requisições por minuto", format: { PainelFormat.decimal($0, 1) })
                    }
                    PainelMetricCard(icon: "timer", title: "Latência p95", meta: "últimas 2 h", value: "298", unit: "ms") {
                        PainelCornerMetric("média", value: "214 ms")
                    } content: {
                        PainelBarSeries(Sample.latency, baseline: .belowMin, axisEvery: 1, label: "Latência p95",
                                        format: { "\(Int($0.rounded()))" })
                    }
                    PainelMetricCard(icon: "exclamationmark.triangle", title: "Erros por hora", meta: "hoje", value: "96", unit: "erros") {
                        PainelCornerMetric("pior hora", value: "10h", tone: theme.colors.warn)
                    } content: {
                        PainelBarSeries(Sample.errors, binned: .hour, label: "Erros por hora", format: { "\(Int($0.rounded()))" },
                                        tone: { $0 > 15 ? .warn : .ok })
                    }
                
                    PainelMetricCard(icon: "square.stack.3d.up", title: "Estado das instâncias", meta: "hoje", value: "96,4", unit: "% ativo") {
                        PainelBreakdown(Sample.states(theme), segments: Sample.stateSegments)
                    }
                    PainelMetricCard(icon: "target", title: "Meta de receita", meta: "dezembro", value: "R$ 312,4", unit: "mil") {
                        PainelRingStats(progress: 0.78, caption: "da meta") {
                            PainelSideStat("Faltam", value: "87,6", unit: "mil")
                            PainelSideStat("Ritmo diário", value: "14,9", unit: "mil")
                        }
                    }
                    PainelMetricCard(icon: "cpu", title: "CPU do cluster", meta: "média 5 min", value: "71", unit: "%", status: .warn) {
                        PainelArcGauge(value: 71, scale: 0...100,
                                       zones: [PainelGaugeZone(0...60, color: theme.colors.accent),
                                               PainelGaugeZone(60...85, color: theme.colors.warn),
                                               PainelGaugeZone(85...100, color: theme.colors.crit)],
                                       status: "Acima do normal", statusColor: theme.colors.warn,
                                       note: "normal até 60% · 7 dias: 48%", label: "CPU")
                    }
                }
            }
        }
    }

    // MARK: Periods

    private var periods: some View {
        VStack(alignment: .leading, spacing: u) {
            sectionTitle("Períodos", "PainelDayColumns")
            PainelPanel(icon: "calendar", title: "Últimos 7 dias", note: "dom 21/12 em andamento") {
                PainelDayColumns(days: Sample.days(), rows: Sample.dayRows)
                    .frame(height: 420)
            }
        }
    }

    // MARK: Controls

    private var controls: some View {
        VStack(alignment: .leading, spacing: u) {
            sectionTitle("Controles e detalhes", "PainelDeltaCard · PainelRangeTrend · PainelChipGrid · PainelLogViewer · PainelActionTile · PainelToggleTile · PainelUptimeRow")
            VStack(spacing: u * 0.9) {
                PainelFlowGrid(minColumnWidth: 220, maxColumns: 4, spacing: u * 0.9, minRowHeight: 170) {
                    PainelDeltaCard(icon: "tray.full", title: "Tempo na fila", meta: "p50", value: "0,93", unit: "s",
                                    delta: PainelDelta(change: 0.21, percent: 29.2, window: "59m", upIsGood: false), series: Sample.queueSpark)
                    PainelDeltaCard(icon: "exclamationmark.bubble", title: "Taxa de erro", meta: "5 min", value: "3,6", unit: "%",
                                    status: .warn, delta: PainelDelta(change: 1.9, percent: 112, window: "1h", upIsGood: false),
                                    series: Sample.errorSpark)
                    PainelDeltaCard(icon: "cart", title: "Pedidos por minuto", meta: "agora", value: "8,4", unit: "mil",
                                    delta: PainelDelta(change: -0.6, percent: -6.7, window: "24h", upIsGood: true), series: Sample.saleSpark)
                    PainelDeltaCard(icon: "person.2", title: "Sessões ativas", meta: "agora", value: "1.204",
                                    delta: PainelDelta(change: 96, percent: 8.7, window: "1h", upIsGood: true, digits: 0),
                                    series: Sample.saleSpark.reversed())
                }
            }
            VStack(spacing: u * 0.9) {
                PainelFlowGrid(minColumnWidth: 320, maxColumns: 6, spacing: u * 0.9, minRowHeight: 0) {
                    PainelPanel(icon: "chart.xyaxis.line", title: "Conexões abertas", note: "banco principal", fill: true) {
                        PainelRangeTrend(Sample.ranges, selection: $range, label: "Conexões abertas", format: { "\(Int($0.rounded()))" })
                    }
                    .frame(minHeight: 290)
                    .painelSpan(2)
                    PainelPanel(icon: "square.grid.2x2", title: "Serviços", note: "10 monitorados", status: .crit, fill: true) {
                        PainelChipGrid(Sample.chips)
                    }
                
                    PainelPanel(icon: "text.alignleft", title: "Logs", note: "últimos 5 min", fill: true) {
                        PainelLogViewer(Sample.logs, initialQuery: "timeout")
                    }
                    .painelSpan(2)
                    PainelPanel(icon: "checkmark.seal", title: "Uptime", note: "90 dias", fill: true) {
                        VStack(spacing: u * 0.9) {
                            PainelUptimeRow(name: "vitrine-web", percent: 99.98, days: Sample.uptimeA)
                            PainelDivider()
                            PainelUptimeRow(name: "agenda-api", percent: 99.41, days: Sample.uptimeB)
                            PainelDivider()
                            PainelUptimeRow(name: "cobranca-worker", percent: 97.8, days: Sample.uptimeC)
                        }
                    }
                }
            }
            VStack(spacing: u * 0.9) {
                PainelFlowGrid(minColumnWidth: 220, maxColumns: 4, spacing: u * 0.9, minRowHeight: 112) {
                    PainelActionTile(icon: "arrow.clockwise", title: "Reiniciar worker", subtitle: "cobranca-worker",
                                     perform: { try? await Task.sleep(for: .seconds(1.5)); return true })
                    PainelActionTile(icon: "trash", title: "Limpar cache", subtitle: "Limpando…", state: .running)
                    PainelActionTile(icon: "arrow.up.circle", title: "Publicar versão", subtitle: "2.5.0 publicada", state: .done)
                    PainelActionTile(icon: "externaldrive", title: "Backup agora", subtitle: "Falhou há 2 min", state: .failed)
                }
                PainelFlowGrid(minColumnWidth: 220, maxColumns: 4, spacing: u * 0.9, minRowHeight: 72) {
                    PainelToggleTile(icon: "bell", title: "Alertas", onText: "Avisando no canal", offText: "Silenciado", isOn: $alerts)
                    PainelToggleTile(icon: "wrench.and.screwdriver", title: "Manutenção", onText: "Página de aviso no ar",
                                     offText: "Site aberto", isOn: $maintenance)
                    PainelToggleTile(icon: "arrow.triangle.branch", title: "Deploy automático", onText: "A cada push na main",
                                     offText: "Só manual", isOn: $autoDeploy)
                    PainelToggleTile(icon: "moon", title: "Modo noturno", onText: "Escala reduzida", offText: "Escala normal", isOn: $night)
                }
            }
        }
    }

    // MARK: Status

    private var status: some View {
        let broken = Sample.pipelines.filter { $0.state == .failed }.count
        return VStack(alignment: .leading, spacing: u) {
            sectionTitle("Status e tabelas", "PainelStatusHeader · PainelSparkTable · PainelProviderCard · PainelEventList · PainelPipelineList · PainelNumericTable")
            VStack(alignment: .leading, spacing: u * 0.9) {
                PainelStatusHeader(status: .crit, title: "Cobrança · worker: fora do ar",
                                   subtitle: "Agenda · api lenta · Git · CI: degradado · 3 vulnerabilidades críticas",
                                   checkedAt: Sample.now.addingTimeInterval(-12), clock: snapshot ? Sample.now : nil)
                PainelFlowGrid(minColumnWidth: 270, maxColumns: 5, spacing: u * 0.9, fillLastRow: true) {
                    VStack(spacing: u * 0.9) {
                        PainelPanel(icon: "waveform.path.ecg", title: "Meus serviços", note: "\(Sample.services.count) monitorados · a cada 30 s") {
                            PainelSparkTable(Sample.services, nameTitle: "Serviço", sparkTitle: "Latência",
                                             columns: Sample.serviceColumns, threshold: 800)
                        }
                        PainelPanel(icon: "clock.arrow.circlepath", title: "Eventos das últimas 24 h") {
                            PainelEventList(Sample.events)
                        }
                    }
                    .frame(maxHeight: .infinity, alignment: .top)
                    .painelSpan(2)
                    VStack(spacing: u * 0.9) { provider(0); provider(2) }.frame(maxHeight: .infinity, alignment: .top)
                    VStack(spacing: u * 0.9) { provider(1); provider(3) }.frame(maxHeight: .infinity, alignment: .top)
                    VStack(spacing: u * 0.9) {
                        PainelPanel(icon: "arrow.triangle.branch", title: "Pipelines", note: broken > 0 ? "\(broken) quebrado" : nil,
                                    noteStatus: .crit, status: broken > 0 ? .crit : .ok) {
                            PainelPipelineList(Sample.pipelines)
                        }
                        PainelPanel(icon: "shield", title: "Vulnerabilidades abertas", status: .warn) { Sample.vulns }
                        PainelPanel(icon: "shippingbox", title: "Versões", note: "loja") { Sample.releases }
                    }
                    .frame(maxHeight: .infinity, alignment: .top)
                }
            }
        }
    }

    private func provider(_ i: Int) -> some View {
        let p = Sample.providers[i]
        return PainelProviderCard(name: p.name, icon: p.icon, status: p.status, statusText: p.statusText, days: p.days,
                                  components: p.comps, incident: p.incident, source: p.source, stale: p.stale)
    }

    // MARK: Charts

    private var charts: some View {
        let days = Sample.weekdays
        let fmtMs: (Double) -> String = { "\(Int($0))" }
        return VStack(alignment: .leading, spacing: u) {
            sectionTitle("Gráficos", "Todos os gráficos do PlotKit redesenhados: passe o mouse para ver valores, clique para fixar")
            VStack(spacing: u * 0.9) {
                PainelFlowGrid(minColumnWidth: 320, maxColumns: 6, spacing: u * 0.9, minRowHeight: 270) {
                    chart("Donut", "Receita por produto") {
                        HStack(spacing: u * 1.4) {
                            PainelDonut(Sample.shares, size: 150, thickness: 14, selection: $pick) {
                                VStack(spacing: 0) {
                                    Text("1,2 mi").font(theme.number(u, 1.6, .medium)).foregroundStyle(theme.colors.strong)
                                    Text("esta semana").font(theme.captionFont(u)).foregroundStyle(theme.colors.muted)
                                }
                            }
                            PainelLegend(Sample.shares.map { .init($0.label, value: PainelFormat.compact($0.value)) },
                                         mark: .dot, stacked: true, selection: $pick)
                        }
                    }
                    chart("Pizza", "Disco por projeto") {
                        PainelDonut(Sample.shares, size: 160, variant: .pie, gap: 0.02).frame(maxWidth: .infinity)
                    }
                    chart("Anéis", "Janelas de uso") {
                        HStack(spacing: u * 1.4) {
                            PainelRings([.init("5 horas", 0.82), .init("Semana", 0.64), .init("Mês", 0.31)], size: 150)
                            PainelLegend([.init("5 horas", value: "82%"), .init("Semana", value: "64%"), .init("Mês", value: "31%")],
                                         mark: .dot, stacked: true)
                        }
                    }
                
                    chart("Colunas", "Deploys por dia") {
                        PainelColumns(labels: days, series: [PainelSeries("Deploys", [4, 7, 3, 9, 6, 2, 1])], emphasis: .max)
                    }
                    chart("Colunas · empilhadas", "Pipelines por resultado") {
                        PainelColumns(labels: days, series: [PainelSeries("Passou", [12, 15, 9, 18, 14, 4, 3]),
                                                             PainelSeries("Falhou", [2, 4, 6, 3, 1, 0, 1], color: theme.colors.crit)],
                                      mode: .stacked, ticks: true)
                    }
                    chart("Colunas · divergentes", "Linhas adicionadas e removidas") {
                        PainelColumns(labels: days, series: [PainelSeries("Adicionadas", [320, 410, 180, 520, 260, 40, 90], color: theme.colors.accent),
                                                             PainelSeries("Removidas", [120, 260, 90, 310, 180, 20, 30], color: theme.colors.series(index: 2))],
                                      mode: .diverging)
                    }
                
                    chart("Colunas · faixa", "Latência mín–máx por dia (ms)") {
                        PainelColumns(labels: days, series: [PainelSeries("Latência", [])], mode: .floating,
                                      ranges: [60...220, 70...180, 55...420, 80...260, 66...190, 40...120, 45...140],
                                      reference: .init(300, label: "SLO 300 ms"))
                    }
                    chart("Colunas · trilho", "Builds na semana") {
                        PainelColumns(labels: days, series: [PainelSeries("Builds", [5, 8, 6, 9, 7, 3, 2])], track: true)
                    }
                    chart("Linhas", "CPU do servidor (%)") {
                        PainelLines(labels: Sample.hours, series: [PainelSeries("CPU", [22, 18, 25, 41, 63, 58, 72, 49, 38, 44, 30, 26])],
                                    area: .fade, glow: true, every: 3, format: { "\(Int($0))%" }, label: "CPU")
                    }
                
                    chart("Linhas · comparadas", "p95 desta semana e da anterior") {
                        PainelLines(labels: days, series: [PainelSeries("Esta semana", [180, 210, 160, 240, 200, 150, 140]),
                                                           PainelSeries("Anterior", [200, 190, 220, 230, 210, 170, 160], color: theme.colors.faint)],
                                    dots: true, ticks: true, format: fmtMs, label: "p95")
                    }
                    chart("Fluxo", "Sessões por origem") {
                        PainelStream(labels: Sample.hours, series: [PainelSeries("Web", [3, 4, 6, 8, 9, 7, 6, 8, 10, 9, 6, 4]),
                                                                    PainelSeries("App", [1, 2, 2, 3, 4, 4, 3, 2, 3, 4, 3, 2]),
                                                                    PainelSeries("API", [2, 2, 3, 3, 2, 2, 4, 5, 3, 2, 2, 1])],
                                     offset: .stream, every: 3)
                    }
                    chart("Áreas empilhadas", "Memória por serviço (GB)") {
                        PainelStream(labels: Sample.hours, series: [PainelSeries("Banco", [2, 2.1, 2.2, 2.4, 2.6, 2.5, 2.4, 2.6, 2.8, 2.7, 2.5, 2.3]),
                                                                    PainelSeries("API", [1, 1.2, 1.3, 1.8, 2.1, 2, 1.9, 2.2, 2.4, 2.1, 1.6, 1.2]),
                                                                    PainelSeries("Workers", [0.5, 0.6, 0.8, 1.1, 1.3, 1.2, 1, 1.1, 1.3, 1.2, 0.9, 0.7])],
                                     every: 3)
                    }
                
                    chart("Curva", "Tempo de resposta por carga") {
                        PainelCurve([CGPoint(x: 10, y: 40), CGPoint(x: 50, y: 48), CGPoint(x: 100, y: 62), CGPoint(x: 200, y: 95),
                                     CGPoint(x: 300, y: 160), CGPoint(x: 400, y: 280)], height: 180, xUnit: " rps", yUnit: " ms")
                    }
                    chart("Barras horizontais", "Alertas por repositório") {
                        PainelHBars([.init("cobranca-worker", 76), .init("vitrine-web", 101), .init("agenda-api", 37),
                                     .init("portal-web", 66), .init("relatorios", 4)])
                    }
                    chart("Barras · escada", "Horas por projeto") {
                        PainelHBars([.init("Vitrine", 31), .init("Agenda", 24), .init("Cobrança", 18), .init("Portal", 11),
                                     .init("Relatórios", 6)], variant: .stair, format: { "\(Int($0)) h" })
                    }
                
                    chart("Mapa de calor", "Commits por dia e hora") {
                        PainelHeatmap(columns: (0..<12).map { "\($0 * 2)" }, rows: Sample.commits)
                    }
                    chart("Faixa hachurada", "Mínima e máxima do dia (ms)") {
                        PainelHatchedBand(days.enumerated().map { i, day in
                            let low = [60.0, 72, 55, 80, 66, 40, 45][i], high = [220.0, 180, 260, 240, 190, 120, 140][i]
                            return .init(day, high: high, low: low, value: "\(Int(low))–\(Int(high))")
                        }, height: 170, ticks: [0, 100, 200, 300])
                    }
                    chart("Seleção de intervalo", "Requisições por semana, arraste na faixa") {
                        PainelBrush(labels: Sample.weeks, values: Sample.weeks.indices.map { 400 + Double(($0 * 37) % 120) + Double($0) * 18 },
                                    height: 130)
                    }
                
                    chart("Marcas pequenas", "Anel, medidor e minigráfico") {
                        VStack(alignment: .leading, spacing: u) {
                            HStack(spacing: u) {
                                ForEach([82.0, 45, 93], id: \.self) { v in
                                    PainelRing(value: v, size: 56, color: PainelMeter.tone(v, theme: theme)) {
                                        Text("\(Int(v))").font(theme.number(u, 0.95, .medium)).foregroundStyle(theme.colors.strong)
                                    }
                                }
                            }
                            ForEach([("RAM", 24.0), ("Disco", 71.0), ("Swap", 88.0)], id: \.0) { name, v in
                                HStack {
                                    Text(name).frame(width: 46, alignment: .leading).foregroundStyle(theme.colors.muted)
                                    PainelMeter(value: v, color: PainelMeter.tone(v, theme: theme), label: name)
                                    Text("\(Int(v))%").monospacedDigit().frame(width: 40, alignment: .trailing)
                                }
                            }
                            PainelSparkline([4, 6, 5, 8, 7, 11, 9, 12, 10, 14, 13, 16]).frame(height: 36)
                        }
                    }
                    chart("Legenda clicável", "Clique para destacar uma série") {
                        VStack(alignment: .leading, spacing: u) {
                            PainelLegend(Sample.shares.map { .init($0.label) }, mark: .pill, selection: $pick)
                            PainelColumns(labels: days, series: [PainelSeries("Vitrine", [5, 7, 6, 8, 7, 3, 2]),
                                                                 PainelSeries("Agenda", [3, 4, 2, 5, 4, 1, 1]),
                                                                 PainelSeries("Cobrança", [2, 1, 3, 2, 2, 0, 1])],
                                          height: 150, selection: $pick)
                        }
                    }
                    chart("Status", "Faixa de 90 dias e linhas") {
                        VStack(alignment: .leading, spacing: u * 0.6) {
                            PainelUptimeStrip(Sample.providers[0].days!)
                            PainelPipelineList(Array(Sample.pipelines.prefix(3)))
                        }
                    }
                }
            }
        }
    }

    private func chart<C: View>(_ title: String, _ subtitle: String, @ViewBuilder _ content: () -> C) -> some View {
        let icon: String = switch title.split(separator: " ").first.map(String.init) ?? "" {
        case "Donut", "Pizza", "Anéis": "chart.pie"
        case "Linhas", "Curva", "Fluxo", "Áreas", "Faixa", "Seleção": "chart.xyaxis.line"
        case "Mapa": "square.grid.3x3"
        case "Marcas": "gauge.with.dots.needle.33percent"
        case "Status": "waveform.path.ecg"
        default: "chart.bar.xaxis"
        }
        return PainelPanel(icon: icon, title: subtitle, note: title, fill: true) {
            content().padding(.top, u * 0.4)
        }
        .frame(minHeight: 270)
    }
}

/// Light/dark switch drawn in SwiftUI (so it shows in offscreen snapshots too).
struct ThemeSwitch: View {
    @Binding var dark: Bool
    @Themed private var theme
    @Environment(\.painelUnit) private var u

    var body: some View {
        HStack(spacing: 2) {
            option("Claro", icon: "sun.max", on: !dark) { dark = false }
            option("Escuro", icon: "moon", on: dark) { dark = true }
        }
        .padding(3)
        .background(theme.colors.track, in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tema")
    }

    private func option(_ title: String, icon: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: { withAnimation(theme.motion.spring) { action() } }) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                Text(title)
            }
            .font(theme.font(u, 0.92, .medium))
            .foregroundStyle(on ? theme.colors.strong : theme.colors.muted)
            .padding(.horizontal, 12).padding(.vertical, 5)
            .background(on ? theme.colors.card : .clear, in: Capsule())
            .shadow(color: on && theme.cardShadow ? .black.opacity(0.08) : .clear, radius: 2, y: 1)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
