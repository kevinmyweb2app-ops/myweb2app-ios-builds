import WidgetKit
import SwiftUI

struct HomeMovixEntry: TimelineEntry {
    let date: Date
    let appName: String
}

struct HomeMovixProvider: TimelineProvider {
    func placeholder(in context: Context) -> HomeMovixEntry {
        HomeMovixEntry(date: Date(), appName: "Home - Movix")
    }

    func getSnapshot(in context: Context, completion: @escaping (HomeMovixEntry) -> Void) {
        completion(HomeMovixEntry(date: Date(), appName: "Home - Movix"))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HomeMovixEntry>) -> Void) {
        let entry = HomeMovixEntry(date: Date(), appName: "Home - Movix")
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date())!
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }
}

struct HomeMovixWidgetEntryView: View {
    var entry: HomeMovixEntry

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
struct HomeMovixWidget: Widget {
    let kind: String = "HomeMovixWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HomeMovixProvider()) { entry in
            HomeMovixWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Home - Movix")
        .description("Quick access to Home - Movix")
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
