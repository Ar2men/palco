import WidgetKit
import SwiftUI

// Same as DEFAULT_LEAGUES in lib.js.
// shortcut: fixed leagues, the widget can't read the leagues you pick inside Palco; upgrade with an App Group if that matters.
let leagues = ["mex.1", "eng.1", "esp.1", "uefa.champions"]
let api = "https://site.api.espn.com/apis/site/v2/sports/soccer"

struct Match: Identifiable, Sendable {
    let id, league, home, away, homeScore, awayScore, detail, state: String // state: pre | in | post
    let date: Date
    var link: URL { URL(string: "palco://partido/\(league)/\(id)")! }
    // Live first, then upcoming by kickoff, then finished, most recent first.
    var order: (Int, Double) {
        let t = date.timeIntervalSince1970
        switch state {
        case "in": return (0, t)
        case "pre": return (1, t)
        default: return (2, -t)
        }
    }
}

// Only the bits of ESPN's scoreboard JSON the widget uses.
private struct Board: Decodable { let events: [Event]? }
private struct Event: Decodable { let id: String; let date: String; let status: Status; let competitions: [Comp] }
private struct Status: Decodable { let type: Kind }
private struct Kind: Decodable { let state: String; let shortDetail: String }
private struct Comp: Decodable { let competitors: [Side] }
private struct Side: Decodable { let homeAway: String; let score: String?; let team: Team }
private struct Team: Decodable { let abbreviation: String?; let shortDisplayName: String? }

private func parseDate(_ s: String) -> Date? {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    for format in ["yyyy-MM-dd'T'HH:mmX", "yyyy-MM-dd'T'HH:mm:ssX"] { // ESPN sends "2026-12-08T20:00Z"
        f.dateFormat = format
        if let d = f.date(from: s) { return d }
    }
    return nil
}

private func dayString(_ d: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyyMMdd"
    return f.string(from: d)
}

private func fetchDay(_ league: String, _ day: String) async -> [Match]? {
    guard let url = URL(string: "\(api)/\(league)/scoreboard?dates=\(day)"),
          let response = try? await URLSession.shared.data(from: url),
          let board = try? JSONDecoder().decode(Board.self, from: response.0) else { return nil }
    return (board.events ?? []).compactMap { e in
        guard let c = e.competitions.first,
              let h = c.competitors.first(where: { $0.homeAway == "home" }),
              let a = c.competitors.first(where: { $0.homeAway == "away" }),
              let date = parseDate(e.date) else { return nil }
        return Match(id: e.id, league: league,
                     home: h.team.shortDisplayName ?? h.team.abbreviation ?? "?",
                     away: a.team.shortDisplayName ?? a.team.abbreviation ?? "?",
                     homeScore: h.score ?? "", awayScore: a.score ?? "",
                     detail: e.status.type.shortDetail, state: e.status.type.state, date: date)
    }
}

/// Today's and tomorrow's matches of every league; nil when every request failed (offline).
func loadMatches(now: Date = Date()) async -> [Match]? {
    let days = [now, now.addingTimeInterval(86400)].map(dayString)
    var all: [Match] = []
    var anyOK = false
    await withTaskGroup(of: [Match]?.self) { group in
        for lg in leagues { for day in days { group.addTask { await fetchDay(lg, day) } } }
        for await result in group {
            if let r = result { anyOK = true; all += r }
        }
    }
    guard anyOK else { return nil }
    var seen = Set<String>()
    return all
        .filter { seen.insert($0.id).inserted }
        .filter { $0.state != "post" || Calendar.current.isDateInToday($0.date) }
        .sorted { $0.order < $1.order }
}

struct Entry: TimelineEntry {
    let date: Date
    let matches: [Match]
    let failed: Bool
}

struct Provider: TimelineProvider {
    private static let sample = [
        Match(id: "1", league: "mex.1", home: "América", away: "Cruz Azul", homeScore: "1", awayScore: "0", detail: "63'", state: "in", date: Date()),
        Match(id: "2", league: "eng.1", home: "Arsenal", away: "Chelsea", homeScore: "", awayScore: "", detail: "", state: "pre", date: Date().addingTimeInterval(7200)),
        Match(id: "3", league: "esp.1", home: "Real Madrid", away: "Barcelona", homeScore: "", awayScore: "", detail: "", state: "pre", date: Date().addingTimeInterval(90000)),
    ]

    func placeholder(in context: Context) -> Entry { Entry(date: Date(), matches: Self.sample, failed: false) }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        if context.isPreview { return completion(placeholder(in: context)) }
        Task { completion(Entry(date: Date(), matches: await loadMatches() ?? [], failed: false)) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        Task {
            let now = Date()
            let matches = await loadMatches(now: now)
            let list = matches ?? []
            // Live: every 5 min. Otherwise every 30 min, or right at the next kickoff. iOS may stretch these.
            var next = now.addingTimeInterval(list.contains { $0.state == "in" } ? 300 : 1800)
            if let kickoff = list.first(where: { $0.state == "pre" && $0.date > now })?.date, kickoff < next { next = kickoff }
            if matches == nil { next = now.addingTimeInterval(600) }
            completion(Timeline(entries: [Entry(date: now, matches: list, failed: matches == nil)], policy: .after(next)))
        }
    }
}

// Palco colors (styles.css: --turf, --yellow, --chalk).
private let turf = Color(red: 0.12, green: 0.35, blue: 0.23)
private let deep = Color(red: 0.06, green: 0.11, blue: 0.08)
private let yellow = Color(red: 0.95, green: 0.76, blue: 0.19)
private let chalk = Color(red: 0.96, green: 0.97, blue: 0.96)

private func kickoff(_ d: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "es_MX")
    f.dateFormat = Calendar.current.isDateInToday(d) ? "HH:mm" : "EEE HH:mm"
    return f.string(from: d)
}

struct Row: View {
    let m: Match
    var compact = false
    var body: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text(m.home).lineLimit(1)
                Text(m.away).lineLimit(1)
            }
            .font(.system(size: compact ? 12 : 13, weight: .semibold))
            .foregroundColor(chalk)
            Spacer(minLength: 4)
            if m.state != "pre" {
                VStack(alignment: .trailing, spacing: 1) {
                    Text(m.homeScore)
                    Text(m.awayScore)
                }
                .font(.system(size: compact ? 13 : 15, weight: .bold).monospacedDigit())
                .foregroundColor(m.state == "in" ? yellow : chalk)
            }
            if !compact {
                Text(m.state == "pre" ? kickoff(m.date) : m.detail)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(m.state == "in" ? yellow : chalk.opacity(0.65))
                    .frame(width: 62, alignment: .trailing)
                    .lineLimit(1)
            } else if m.state == "pre" {
                Text(kickoff(m.date))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(chalk.opacity(0.65))
            }
        }
    }
}

struct PalcoWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    private var limit: Int { family == .systemLarge ? 7 : family == .systemMedium ? 3 : 2 }

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemSmall ? 6 : 7) {
            HStack {
                Text("PALCO").font(.system(size: 12, weight: .heavy)).foregroundColor(yellow)
                Spacer()
                if entry.matches.contains(where: { $0.state == "in" }) {
                    Text("● EN VIVO").font(.system(size: 10, weight: .bold)).foregroundColor(yellow)
                }
            }
            if entry.matches.isEmpty {
                Spacer()
                Text(entry.failed ? "Sin conexión" : "Sin partidos hoy ni mañana")
                    .font(.system(size: 13, weight: .medium)).foregroundColor(chalk.opacity(0.75))
                Spacer()
            } else {
                ForEach(entry.matches.prefix(limit)) { m in
                    if family == .systemSmall {
                        Row(m: m, compact: true)
                    } else {
                        Link(destination: m.link) { Row(m: m) }
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .widgetURL(family == .systemSmall ? entry.matches.first?.link : nil)
        .palcoBackground()
    }
}

extension View {
    @ViewBuilder func palcoBackground() -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            containerBackground(LinearGradient(colors: [turf, deep], startPoint: .top, endPoint: .bottom), for: .widget)
        } else {
            padding().background(LinearGradient(colors: [turf, deep], startPoint: .top, endPoint: .bottom))
        }
    }
}

@main
struct PalcoWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PalcoWidget", provider: Provider()) { PalcoWidgetView(entry: $0) }
            .configurationDisplayName("Palco")
            .description("Partidos en vivo y próximos de Liga MX, Premier, LaLiga y Champions.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
