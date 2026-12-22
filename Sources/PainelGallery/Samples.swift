import Foundation
import PainelKit
import SwiftUI

/// Invented, deterministic sample data: services, deploys, requests and
/// revenue-like numbers. No real people, clients or repositories.
@MainActor
enum Sample {
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        c.locale = Locale(identifier: "pt_BR")
        return c
    }()

    /// The gallery's "now": a fixed afternoon so every snapshot is the same.
    static let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 14, minute: 32))!
    static let midnight = calendar.startOfDay(for: now)

    static func at(_ hour: Double) -> Date { midnight.addingTimeInterval(hour * 3600) }

    /// A smooth, repeatable wobble in about -1...1.
    static func wave(_ x: Double, _ seed: Double = 1) -> Double {
        sin(x * 1.3 + seed) * 0.6 + sin(x * 0.47 + seed * 2.1) * 0.3 + sin(x * 3.1 + seed * 0.7) * 0.1
    }

    // MARK: Metrics

    /// Requests per minute through the day (thousands).
    static let requests: [PainelPoint] = stride(from: 0.0, through: 14.5, by: 0.25).map { h in
        let day = h < 7 ? 1.1 + h * 0.08 : 1.6 + (h - 7) * 0.42 - (h > 12 ? (h - 12) * 0.25 : 0)
        return PainelPoint(at(h), max(0.4, day + wave(h, 0.4) * 0.18))
    }

    /// p95 latency of the last two hours, ~40 samples.
    static let latency: [PainelPoint] = (0..<40).map { i in
        let h = 12.5 + Double(i) * 0.05
        return PainelPoint(at(h), 212 + wave(Double(i) * 0.45, 2) * 26 + (i > 33 ? Double(i - 33) * 14 : 0))
    }

    /// 5xx errors per hour.
    static let errors: [PainelPoint] = (0..<15).map { h in
        let base = h < 7 ? 2.0 : 6.0
        return PainelPoint(at(Double(h)), max(0, base + wave(Double(h), 0.9) * 4 + (h == 10 ? 22 : h == 11 ? 14 : 0)))
    }

    static func states(_ t: PainelTheme) -> [PainelShare] { [
        PainelShare("Ativo", value: 9.6, text: "9h36"),
        PainelShare("Ocioso", value: 3.2, text: "3h12"),
        PainelShare("Escalando", value: 1.2, text: "1h12"),
        PainelShare("Em falha", value: 0.5, text: "30 min", color: t.colors.crit),
    ] }

    static let stateSegments: [PainelSegment] = {
        let pattern: [(Int, Double)] = [(1, 70), (0, 90), (2, 20), (0, 160), (3, 12), (0, 60), (2, 25), (0, 120),
                                        (1, 60), (0, 80), (3, 18), (0, 50), (2, 27), (1, 62)]
        var t = at(0)
        return pattern.map { cat, minutes in
            let end = t.addingTimeInterval(minutes * 60)
            defer { t = end }
            return PainelSegment(start: t, end: end, category: cat)
        }
    }()

    // MARK: Day columns

    static func days() -> [PainelDayHeader] {
        let names = ["Seg", "Ter", "Qua", "Qui", "Sex", "Sáb", "Dom"]
        return (0..<7).map { i in
            let d = calendar.date(byAdding: .day, value: i - 6, to: midnight)!
            let c = calendar.dateComponents([.day, .month], from: d)
            return PainelDayHeader(names[i], sub: String(format: "%02d/%02d", c.day!, c.month!), isCurrent: i == 6)
        }
    }

    static let dayRows: [PainelDayRow] = {
        let deploys: [(Int, Int)] = [(6, 0), (9, 1), (4, 0), (11, 3), (7, 0), (1, 0), (3, 1)]
        let reqs: [Double] = [1.82, 1.94, 2.06, 2.31, 2.12, 0.88, 0.71]
        let revenue: [(Double, Double)] = [(18_420, 4_100), (21_050, 5_600), (19_880, 3_900), (24_310, 7_200),
                                           (22_640, 6_050), (9_120, 1_800), (7_480, 1_350)]
        return [
            PainelDayRow(icon: "arrow.up.circle", title: "Deploys", value: "\(deploys.map(\.0).reduce(0, +))",
                         caption: "\(deploys.map(\.1).reduce(0, +)) falharam", weight: 1, floor: 6,
                         cells: deploys.map { n, failed in
                             PainelDayCell(Double(n), text: "\(n)", part: n > 0 ? Double(n - failed) / Double(n) : nil,
                                           caption: failed > 0 ? "\(failed) falha\(failed > 1 ? "s" : "")" : nil,
                                           status: failed >= 3 ? .crit : .ok)
                         }),
            PainelDayRow(icon: "arrow.left.arrow.right", title: "Requisições", value: "11,8 mi", caption: "na semana",
                         weight: 1, floor: 2,
                         cells: reqs.map { PainelDayCell($0, text: PainelFormat.decimal($0, 2) + " mi") }),
            PainelDayRow(icon: "dollarsign.circle", title: "Receita", value: "R$ 122,9 mil", caption: "30% de novos clientes",
                         weight: 1, floor: 20_000,
                         cells: revenue.map { total, new in
                             PainelDayCell(total, text: PainelFormat.decimal(total / 1000, 1) + " mil", part: new / total,
                                           caption: PainelFormat.decimal(new / 1000, 1) + " novos")
                         }),
        ]
    }()

    // MARK: Status

    static func latencySeries(_ base: Double, spread: Double, seed: Double, fails: Set<Int> = [], spike: Int? = nil) -> [Double?] {
        (0..<60).map { i in
            if fails.contains(i) { return nil }
            var v = base + wave(Double(i) * 0.35, seed) * spread
            if let spike, i >= spike { v += Double(i - spike) * spread * 0.4 }
            return max(20, v)
        }
    }

    static func service(_ name: String, _ tag: String, message: String? = nil, status: PainelStatus = .ok,
                        series: [Double?] = [], p95: Double? = nil, err: Double? = nil, up: Double? = nil,
                        now: Double? = nil, failed: Bool = false) -> PainelSparkRow {
        PainelSparkRow(name: name, tag: tag, message: message, status: status, series: series,
                       values: status == .unknown ? ["—", "—", "—", "—"]
                           : [PainelFormat.ms(p95), PainelFormat.percent(err), PainelFormat.percent(up), failed ? "falhou" : PainelFormat.ms(now)],
                       tones: [2: (up ?? 100) < 99 ? .warn : .ok, 3: failed ? .crit : (status.isProblem ? status : .ok)])
    }

    static let services: [PainelSparkRow] = [
        service("Vitrine", "web", series: latencySeries(180, spread: 40, seed: 1), p95: 262, err: 0, up: 100, now: 171),
        service("Vitrine", "api", series: latencySeries(120, spread: 30, seed: 2), p95: 198, err: 0.2, up: 99.98, now: 133),
        service("Agenda", "api", message: "Lento", status: .warn, series: latencySeries(520, spread: 160, seed: 3, spike: 40),
                p95: 1900, err: 4.1, up: 99.4, now: 1240),
        service("Cobrança", "worker", message: "Fora do ar · 4 min", status: .crit,
                series: latencySeries(260, spread: 50, seed: 4, fails: Set(52..<60)), p95: 2400, err: 12, up: 98.1, failed: true),
        service("Portal", "web", series: latencySeries(240, spread: 60, seed: 5), p95: 341, err: 0, up: 100, now: 228),
        service("Relatórios", "db", series: latencySeries(60, spread: 18, seed: 6), p95: 92, err: 0, up: 100, now: 58),
        service("Busca", "api", message: "Aguardando a primeira verificação", status: .unknown),
    ]

    static let serviceColumns = [PainelColumn("p95", width: 4), PainelColumn("Erros", width: 3.2),
                                 PainelColumn("Uptime", width: 4.6), PainelColumn("Agora", width: 4.4)]

    static let events: [PainelEvent] = [
        PainelEvent(status: .ok, title: "Portal web voltou", detail: "após 3 min", trailing: "13:58"),
        PainelEvent(status: .crit, title: "Cobrança worker caiu", detail: "timeout", trailing: "14:28"),
        PainelEvent(status: .warn, title: "Agenda api lenta", detail: "p95 1,9 s", trailing: "14:21"),
        PainelEvent(status: .info, title: "Deploy de vitrine-web", detail: "main", trailing: "12:40"),
        PainelEvent(status: .ok, title: "Relatórios db voltou", trailing: "ontem"),
        PainelEvent(status: .info, title: "Manutenção agendada no banco", detail: "sáb 02:00", trailing: "ontem"),
    ]

    static let pipelines: [PainelPipeline] = [
        PainelPipeline(repo: "cobranca-worker", branch: "main", workflow: "deploy", state: .failed, age: "6 min"),
        PainelPipeline(repo: "vitrine-web", branch: "main", workflow: "build", state: .running, age: "agora"),
        PainelPipeline(repo: "agenda-api", branch: "dev", workflow: "tests", state: .passed, result: "3 min", age: "22 min"),
        PainelPipeline(repo: "portal-web", branch: "main", workflow: "deploy", state: .passed, result: "5 min", age: "1 h"),
        PainelPipeline(repo: "relatorios", branch: "main", workflow: "lint", state: .passed, result: "48 s", age: "2 h"),
    ]

    static func incidents(_ spec: [(Int, Int, PainelIncidentSpan.Impact)]) -> [PainelIncidentSpan] {
        spec.map { back, length, impact in
            let start = calendar.date(byAdding: .day, value: -back, to: now)!
            return PainelIncidentSpan(start: start, end: calendar.date(byAdding: .day, value: length, to: start), impact: impact)
        }
    }

    struct Provider {
        var name: String, icon: String, status: PainelStatus, statusText: String?, days: PainelUptimeDays?
        var comps: [PainelComponent], incident: PainelEvent?, source: String, stale: String?
    }

    static let providers: [Provider] = [
        Provider(name: "Git", icon: "chevron.left.forwardslash.chevron.right", status: .warn, statusText: "Instável",
                 days: .build(incidents([(0, 0, .minor), (9, 0, .minor), (23, 1, .major), (41, 0, .minor), (66, 0, .minor)]),
                              now: now, calendar: calendar),
                 comps: [PainelComponent("Repositórios"), PainelComponent("API"), PainelComponent("CI", status: .warn, label: "Degradado"),
                         PainelComponent("Pacotes")],
                 incident: PainelEvent(status: .warn, title: "Atrasos na fila do CI", detail: "Investigando", trailing: "começou há 17 min"),
                 source: "status do provedor", stale: nil),
        Provider(name: "CDN", icon: "cloud", status: .ok, statusText: nil,
                 days: .build(incidents([(14, 0, .minor), (52, 0, .minor)]), now: now, calendar: calendar),
                 comps: [PainelComponent("Cache"), PainelComponent("DNS"), PainelComponent("Funções")],
                 incident: nil, source: "status do provedor", stale: nil),
        Provider(name: "Hospedagem", icon: "server.rack", status: .ok, statusText: nil,
                 days: .build(incidents([(31, 0, .major)]), now: now,
                              coverageFrom: calendar.date(byAdding: .day, value: -61, to: now), calendar: calendar),
                 comps: [PainelComponent("Builds"), PainelComponent("Borda"), PainelComponent("Domínios")],
                 incident: nil, source: "feed RSS", stale: "parado há 6 min"),
        Provider(name: "Banco gerenciado", icon: "cylinder.split.1x2", status: .ok, statusText: nil, days: nil, comps: [],
                 incident: nil, source: "status do provedor", stale: nil),
    ]

    static let vulns = PainelNumericTable(
        columns: [PainelColumn("Repositório", alignment: .leading), PainelColumn("Críticas", width: 3.6),
                  PainelColumn("Altas", width: 2.6), PainelColumn("Médias", width: 3.6)],
        rows: [PainelTableRow(["cobranca-worker", "2", "5", "11"], tones: [1: .warn]),
               PainelTableRow(["vitrine-web", "1", "3", "7"], tones: [1: .warn]),
               PainelTableRow(["agenda-api", "0", "4", "2"]),
               PainelTableRow(["portal-web", "0", "1", "6"])],
        footer: "+ 4 repositórios sem alertas")

    static let releases = PainelNumericTable(
        columns: [PainelColumn("App", alignment: .leading), PainelColumn("Publicada", width: 4.2), PainelColumn("Último build", width: 7.6)],
        rows: [PainelTableRow(["Diário", "2.4.1", "2.5.0 · 2 h"], detail: "2.5.0 em revisão", detailStatus: .info),
               PainelTableRow(["Rotas", "1.9.0", "1.9.1 · 1 d"], tones: [2: .warn], detail: "1.9.1 rejeitada", detailStatus: .warn),
               PainelTableRow(["Caixa", "3.0.2", "3.0.2 · 6 d"])])

    // MARK: Charts

    static let weekdays = ["Seg", "Ter", "Qua", "Qui", "Sex", "Sáb", "Dom"]
    static let hours = (0..<12).map { "\($0 * 2)h" }
    static let weeks = (1...24).map { "S\($0)" }

    static let shares: [PainelSlice] = [.init("Assinaturas", 620_000), .init("Avulso", 380_000), .init("Serviços", 140_000),
                                        .init("Outros", 90_000)]

    static let commits: [PainelHeatmap.Row] = weekdays.enumerated().map { day, label in
        PainelHeatmap.Row(label, (0..<12).map { hour in
            let base = Double((day * 7 + hour * 13) % 11)
            return hour > 3 && hour < 11 && day < 5 ? base : base * 0.2
        })
    }
}

// MARK: Controls section

extension Sample {
    static let queueSpark: [Double] = (0..<40).map { (i: Int) -> Double in 0.52 + wave(Double(i) * 0.3, 3) * 0.08 + Double(i) * 0.006 }
    static let errorSpark: [Double] = (0..<40).map { (i: Int) -> Double in
        let tail: Double = i > 30 ? Double(i - 30) * 0.25 : 0
        return 1.4 + wave(Double(i) * 0.4, 5) * 0.3 + tail
    }
    static let saleSpark: [Double] = (0..<40).map { (i: Int) -> Double in 9 + wave(Double(i) * 0.25, 7) * 1.5 - Double(i) * 0.04 }

    static let ranges: [PainelRange] = [
        PainelRange("1h", points: (0..<60).map { (i: Int) -> PainelPoint in
            let v: Double = 38 + wave(Double(i) * 0.3, 1.2) * 7
            return PainelPoint(now.addingTimeInterval(Double(i - 59) * 60), v)
        }, axisUnit: .minute, axisEvery: 15),
        PainelRange("24h", points: (0..<96).map { (i: Int) -> PainelPoint in
            let h = Double(i) * 0.25
            let bump: Double = 10 * exp(-pow((h - 13.5) / 4, 2))
            let v: Double = 30 + wave(h * 0.5, 2.2) * 12 + bump
            return PainelPoint(now.addingTimeInterval((h - 24) * 3600), v)
        }, axisUnit: .hour, axisEvery: 6),
        PainelRange("7d", points: (0..<84).map { (i: Int) -> PainelPoint in
            let d = Double(i) / 12
            let v: Double = 34 + wave(d * 2, 3.1) * 10
            return PainelPoint(now.addingTimeInterval((d - 7) * 86400), v)
        }, axisUnit: .day, axisEvery: 2),
    ]

    static let chips: [PainelChip] = [
        PainelChip("vitrine-web"), PainelChip("vitrine-api"), PainelChip("agenda-api", status: .warn),
        PainelChip("cobranca-worker", status: .crit), PainelChip("portal-web"), PainelChip("relatorios-db"),
        PainelChip("busca-api"), PainelChip("fila-eventos", status: .warn), PainelChip("cdn-borda"), PainelChip("auth"),
    ]

    private static let rawLogs: [(String, String, PainelLogLine.Level, String)] = [
        ("vitrine-api", "14:31:02", PainelLogLine.Level.info, "GET /pedidos 200 112ms"),
        ("cobranca", "14:31:05", .error, "timeout ao chamar gateway de pagamento após 30s"),
        ("agenda-api", "14:31:07", .warn, "pool de conexões em 92% (46/50)"),
        ("vitrine-api", "14:31:09", .info, "GET /produtos?pagina=3 200 88ms"),
        ("cobranca", "14:31:12", .error, "retry 3/3 falhou: timeout no gateway"),
        ("auth", "14:31:14", .debug, "token renovado para sessão 7f3c"),
        ("agenda-api", "14:31:18", .info, "POST /reservas 201 240ms"),
        ("fila-eventos", "14:31:21", .warn, "atraso de consumo 48s na partição 2"),
        ("cobranca", "14:31:25", .info, "circuito aberto, novas tentativas em 60s"),
        ("portal-web", "14:31:27", .info, "GET / 200 41ms"),
        ("cobranca", "14:31:30", .error, "fatura 88213 não processada: timeout"),
        ("vitrine-api", "14:31:33", .info, "GET /carrinho 200 64ms"),
    ]
    static let logs: [PainelLogLine] = rawLogs.enumerated().map { i, l in
        PainelLogLine(id: i, source: l.0, time: l.1, level: l.2, message: l.3)
    }

    static let uptimeA = PainelUptimeDays.build(incidents([(12, 0, .minor)]), now: now, calendar: calendar)
    static let uptimeB = PainelUptimeDays.build(incidents([(3, 0, .minor), (19, 1, .major), (44, 0, .minor)]), now: now, calendar: calendar)
    static let uptimeC = PainelUptimeDays.build(incidents([(0, 0, .major), (2, 1, .major), (8, 0, .minor), (27, 0, .major), (60, 0, .minor)]),
                                                now: now, calendar: calendar)
}
