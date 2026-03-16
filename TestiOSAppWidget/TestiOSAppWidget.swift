import WidgetKit
import SwiftUI

struct TestiOSAppEntry: TimelineEntry {
    let date: Date
    let appName: String
}

struct TestiOSAppProvider: TimelineProvider {
    func placeholder(in context: Context) -> TestiOSAppEntry {
        TestiOSAppEntry(date: Date(), appName: "Test iOS App")
    }

    func getSnapshot(in context: Context, completion: @escaping (TestiOSAppEntry) -> Void) {
        completion(TestiOSAppEntry(date: Date(), appName: "Test iOS App"))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TestiOSAppEntry>) -> Void) {
        let entry = TestiOSAppEntry(date: Date(), appName: "Test iOS App")
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date())!
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }
}

struct TestiOSAppWidgetEntryView: View {
    var entry: TestiOSAppEntry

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
struct TestiOSAppWidget: Widget {
    let kind: String = "TestiOSAppWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TestiOSAppProvider()) { entry in
            TestiOSAppWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Test iOS App")
        .description("Quick access to Test iOS App")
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
