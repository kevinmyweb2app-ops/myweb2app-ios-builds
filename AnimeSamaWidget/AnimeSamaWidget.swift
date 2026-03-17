import WidgetKit
import SwiftUI

struct AnimeSamaEntry: TimelineEntry {
    let date: Date
    let appName: String
}

struct AnimeSamaProvider: TimelineProvider {
    func placeholder(in context: Context) -> AnimeSamaEntry {
        AnimeSamaEntry(date: Date(), appName: "Anime-Sama")
    }

    func getSnapshot(in context: Context, completion: @escaping (AnimeSamaEntry) -> Void) {
        completion(AnimeSamaEntry(date: Date(), appName: "Anime-Sama"))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AnimeSamaEntry>) -> Void) {
        let entry = AnimeSamaEntry(date: Date(), appName: "Anime-Sama")
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date())!
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }
}

struct AnimeSamaWidgetEntryView: View {
    var entry: AnimeSamaEntry

    var body: some View {
        ZStack {
            ContainerRelativeShape()
                .fill(Color(hex: "#3B82F6").gradient)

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
struct AnimeSamaWidget: Widget {
    let kind: String = "AnimeSamaWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AnimeSamaProvider()) { entry in
            AnimeSamaWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Anime-Sama")
        .description("Quick access to Anime-Sama")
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
