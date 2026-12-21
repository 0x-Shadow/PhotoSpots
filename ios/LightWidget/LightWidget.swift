import SwiftUI
import WidgetKit

private struct Window {
    let start: Date
    let end: Date
}

struct LightEntry: TimelineEntry {
    let date: Date
    let title: String
    let detail: String
}

struct LightProvider: TimelineProvider {
    private func data() -> (String, [Window]) {
        guard let raw = UserDefaults(suiteName: "group.com.photospot.photospot")?
            .string(forKey: "lightSnapshot"),
              let bytes = raw.data(using: .utf8),
              let json = (try? JSONSerialization.jsonObject(with: bytes)) as? [String: Any]
        else { return ("PhotoSpot", []) }
        let windows = (json["windows"] as? [[String: Double]] ?? []).compactMap { item -> Window? in
            guard let start = item["start"], let end = item["end"] else { return nil }
            return Window(start: Date(timeIntervalSince1970: start / 1000),
                          end: Date(timeIntervalSince1970: end / 1000))
        }
        return (json["title"] as? String ?? "PhotoSpot", windows)
    }

    private func entry(at date: Date, title: String, windows: [Window]) -> LightEntry {
        guard let next = windows.first(where: { $0.end > date }) else {
            return LightEntry(date: date, title: title, detail: "Open PhotoSpot for light windows")
        }
        let detail = next.start <= date ? "Golden hour now" :
            "Golden hour " + next.start.formatted(date: .omitted, time: .shortened)
        return LightEntry(date: date, title: title, detail: detail)
    }

    func placeholder(in context: Context) -> LightEntry {
        LightEntry(date: Date(), title: "PhotoSpot", detail: "Your next light window")
    }

    func getSnapshot(in context: Context, completion: @escaping (LightEntry) -> Void) {
        let (title, windows) = data()
        completion(entry(at: Date(), title: title, windows: windows))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LightEntry>) -> Void) {
        let (title, windows) = data()
        let now = Date()
        let dates = ([now] + windows.flatMap { [$0.start, $0.end] }.filter { $0 > now }).sorted()
        let entries = dates.map { entry(at: $0, title: title, windows: windows) }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(6 * 3600))))
    }
}

struct LightWidgetView: View {
    let entry: LightEntry
    @Environment(\.colorScheme) private var colorScheme
    private var background: Color {
        colorScheme == .dark ? Color(red: 0.08, green: 0.11, blue: 0.15) :
            Color(red: 0.96, green: 0.97, blue: 0.98)
    }
    private var secondary: Color {
        colorScheme == .dark ? Color(red: 0.82, green: 0.86, blue: 0.94) :
            Color(red: 0.36, green: 0.39, blue: 0.45)
    }
    @ViewBuilder
    var body: some View {
        if #available(iOSApplicationExtension 17.0, *) {
            content.containerBackground(background, for: .widget)
        } else {
            content.background(background)
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 5) {
            Label("PhotoSpot light", systemImage: "sun.horizon")
                .font(.caption)
                .foregroundColor(secondary)
            Text(entry.title).font(.headline).lineLimit(1)
            Text(entry.detail).font(.subheadline).lineLimit(2)
                .foregroundColor(secondary)
        }
        .foregroundColor(colorScheme == .dark ? .white : Color(red: 0.08, green: 0.10, blue: 0.13))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding()
    }
}

@main
struct PhotoSpotLightWidget: Widget {
    let kind = "PhotoSpotLightWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: LightProvider()) { entry in
            LightWidgetView(entry: entry)
        }
        .configurationDisplayName("PhotoSpot light")
        .description("See the next golden-hour window for your saved or recommended spot.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
