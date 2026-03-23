import WidgetKit
import SwiftUI

struct MonAppEntry: TimelineEntry {
    let date: Date
    let appName: String
}

struct MonAppProvider: TimelineProvider {
    func placeholder(in context: Context) -> MonAppEntry {
        MonAppEntry(date: Date(), appName: "Mon App")
    }

    func getSnapshot(in context: Context, completion: @escaping (MonAppEntry) -> Void) {
        completion(MonAppEntry(date: Date(), appName: "Mon App"))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MonAppEntry>) -> Void) {
        let entry = MonAppEntry(date: Date(), appName: "Mon App")
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date())!
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }
}

struct MonAppWidgetEntryView: View {
    var entry: MonAppEntry

    var body: some View {
        ZStack {
            ContainerRelativeShape()
                .fill(Color(hex: "#8B5CF6").gradient)

            VStack(spacing: 8) {
                Image(systemName: "app.fill")
                    .font(.system(size: 32))
                    .foregroundColor(.white)

                Text(entry.appName)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)

                Text("Tap to open")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.7))
            }
        }
    }
}

@main
struct MonAppWidget: Widget {
    let kind: String = "MonAppWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: MonAppProvider()) { entry in
            MonAppWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Mon App")
        .description("Quick access to Mon App")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// Color hex extension
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(.sRGB, red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, opacity: Double(a) / 255)
    }
}
