import SwiftUI
import WidgetKit

/// WidgetKit SwiftUI untuk iOS (MySolat) — berkongsi reka bentuk Kaca Beku 5 Waktu Fardhu
/// (Subuh, Zohor, Asar, Maghrib, Isyak) pada lengkungan orbit + teks sahaja Imsak/Syuruk/Dhuha
/// serta sokongan mod Kaca Gelap, Auto, Kaca Cerah, Ultra-Lutsinar & AMOLED.
///
/// Nota Xcode: Tambah Widget Extension target (`MySolatWidget`) dengan App Group
/// `group.my.noorsolat.mysolat` dan sertakan fail ini untuk mengaktifkan widget pada iPhone/iPad.
struct MySolatPrayerItem: Identifiable {
    let id: String
    let label: String
    let time: String
    let epochMs: Double
    let isCoolMoon: Bool
}

struct MySolatWidgetEntry: TimelineEntry {
    let date: Date
    let zoneCode: String
    let zoneLocation: String
    let hijriDate: String
    let dateMalayShort: String
    let qiblaLabel: String
    let imsak: String
    let syuruk: String
    let dhuha: String
    let prayers: [MySolatPrayerItem]
    let nextIndex: Int
    let countdownText: String
    let themeMode: String
}

struct MySolatTimelineProvider: TimelineProvider {
    private let suiteName = "group.my.noorsolat.mysolat"

    func placeholder(in context: Context) -> MySolatWidgetEntry {
        sampleEntry(for: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (MySolatWidgetEntry) -> Void) {
        completion(loadEntry(for: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MySolatWidgetEntry>) -> Void) {
        let now = Date()
        let entry = loadEntry(for: now)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 5, to: now) ?? now.addingTimeInterval(300)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }

    private func loadEntry(for now: Date) -> MySolatWidgetEntry {
        let d = UserDefaults(suiteName: suiteName) ?? UserDefaults.standard
        let zoneCode = d.string(forKey: "zone_code") ?? "WLY01"
        let zoneLocation = d.string(forKey: "zone_location") ?? "Kuala Lumpur"
        let hijriDate = d.string(forKey: "hijri_date") ?? "22 Rejab 1448H"
        let dateShort = d.string(forKey: "date_malay_short") ?? "Jumaat, 1 Jan 2027"
        let qibla = d.string(forKey: "qibla_label") ?? "293° BL"
        let imsak = d.string(forKey: "time_imsak") ?? "5:56 AM"
        let syuruk = d.string(forKey: "time_syuruk") ?? "7:18 AM"
        let dhuha = d.string(forKey: "time_dhuha") ?? "7:43 AM"
        let themeMode = d.string(forKey: "widget_theme_mode") ?? "dark"

        let prayers = [
            MySolatPrayerItem(id: "fajr", label: "SUBUH", time: d.string(forKey: "time_fajr") ?? "6:06 AM", epochMs: d.double(forKey: "ms_fajr"), isCoolMoon: true),
            MySolatPrayerItem(id: "dhuhr", label: "ZOHOR", time: d.string(forKey: "time_dhuhr") ?? "1:20 PM", epochMs: d.double(forKey: "ms_dhuhr"), isCoolMoon: false),
            MySolatPrayerItem(id: "asr", label: "ASAR", time: d.string(forKey: "time_asr") ?? "4:42 PM", epochMs: d.double(forKey: "ms_asr"), isCoolMoon: false),
            MySolatPrayerItem(id: "maghrib", label: "MAGHRIB", time: d.string(forKey: "time_maghrib") ?? "7:16 PM", epochMs: d.double(forKey: "ms_maghrib"), isCoolMoon: false),
            MySolatPrayerItem(id: "isha", label: "ISYAK", time: d.string(forKey: "time_isha") ?? "8:31 PM", epochMs: d.double(forKey: "ms_isha"), isCoolMoon: true),
        ]

        let nowMs = now.timeIntervalSince1970 * 1000.0
        var nextIdx = 0
        var targetMs = d.double(forKey: "ms_fajr_tomorrow")
        for (idx, p) in prayers.enumerated() where p.epochMs > nowMs {
            nextIdx = idx
            targetMs = p.epochMs
            break
        }

        let countdown: String
        if targetMs > nowMs {
            let mins = max(0, Int(((targetMs - nowMs) + 30_000.0) / 60_000.0))
            if mins == 0 {
                countdown = "(Masuk waktu)"
            } else if mins < 60 {
                countdown = "(Lagi \(mins) min)"
            } else {
                countdown = "(Lagi \(mins / 60)j \(mins % 60)m)"
            }
        } else {
            countdown = "(JAKIM)"
        }

        return MySolatWidgetEntry(
            date: now,
            zoneCode: zoneCode,
            zoneLocation: zoneLocation,
            hijriDate: hijriDate,
            dateMalayShort: dateShort,
            qiblaLabel: qibla,
            imsak: imsak,
            syuruk: syuruk,
            dhuha: dhuha,
            prayers: prayers,
            nextIndex: nextIdx,
            countdownText: countdown,
            themeMode: themeMode
        )
    }

    private func sampleEntry(for date: Date) -> MySolatWidgetEntry {
        loadEntry(for: date)
    }
}

struct MySolatWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    let entry: MySolatWidgetEntry

    private var isLight: Bool {
        entry.themeMode == "light" || (entry.themeMode == "auto" && colorScheme == .light)
    }

    private var primaryText: Color {
        isLight ? Color(red: 0.06, green: 0.09, blue: 0.16) : .white
    }

    private var secondaryText: Color {
        isLight ? Color(red: 0.28, green: 0.34, blue: 0.41) : Color(red: 0.62, green: 0.71, blue: 0.79)
    }

    private var cyanAccent: Color {
        isLight ? Color(red: 0.03, green: 0.57, blue: 0.70) : Color(red: 0.40, green: 0.91, blue: 0.98)
    }

    private var goldAccent: Color {
        isLight ? Color(red: 0.85, green: 0.47, blue: 0.02) : Color(red: 0.99, green: 0.83, blue: 0.30)
    }

    var body: some View {
        let next = entry.prayers[min(entry.nextIndex, entry.prayers.count - 1)]
        VStack(spacing: family == .systemLarge ? 10 : 6) {
            // Header
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Image(systemName: "moon.stars.fill")
                            .foregroundStyle(LinearGradient(colors: [cyanAccent, goldAccent], startPoint: .bottomLeading, endPoint: .topTrailing))
                            .font(.system(size: family == .systemSmall ? 12 : 15))
                        Text("WAKTU SOLAT")
                            .font(.system(size: family == .systemSmall ? 11 : 13, weight: .heavy))
                            .foregroundStyle(primaryText)
                    }
                    Text("\(entry.zoneCode) • \(entry.hijriDate)")
                        .font(.system(size: family == .systemSmall ? 8.5 : 10, weight: .medium))
                        .foregroundStyle(cyanAccent)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 3) {
                    Text(family == .systemSmall ? "\(next.label) • \(next.time)" : "SETERUSNYA: \(next.label) • \(next.time)")
                        .font(.system(size: family == .systemSmall ? 8.5 : 10, weight: .bold))
                        .foregroundStyle(primaryText)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.white.opacity(isLight ? 0.55 : 0.12)))
                        .overlay(Capsule().stroke(LinearGradient(colors: [cyanAccent, goldAccent], startPoint: .leading, endPoint: .trailing), lineWidth: 1))
                    Text(entry.countdownText)
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundStyle(secondaryText)
                }
            }

            // 5-Node Orbital Arc (STRICTLY 5 OBLIGATORY PRAYERS)
            HStack(spacing: 4) {
                ForEach(Array(entry.prayers.enumerated()), id: \.element.id) { idx, item in
                    let isActive = idx == entry.nextIndex
                    let lift: CGFloat = [14, 4, 0, 4, 14][idx]
                    VStack(spacing: isActive ? 5 : 3) {
                        Text(item.label)
                            .font(.system(size: family == .systemSmall ? 6.5 : 8.5, weight: .bold))
                            .foregroundStyle(isActive ? primaryText : secondaryText)
                            .lineLimit(1)
                        ZStack {
                            if isActive {
                                Circle()
                                    .stroke(LinearGradient(colors: [cyanAccent, goldAccent], startPoint: .leading, endPoint: .trailing), lineWidth: 1.8)
                                    .frame(width: family == .systemSmall ? 22 : 28, height: family == .systemSmall ? 22 : 28)
                            }
                            Image(systemName: item.isCoolMoon ? "moon.fill" : "sun.max.fill")
                                .font(.system(size: family == .systemSmall ? 10 : 13))
                                .foregroundStyle(item.isCoolMoon ? Color(red: 0.75, green: 0.84, blue: 0.94) : goldAccent)
                        }
                        Text(item.time.replacingOccurrences(of: " AM", with: "").replacingOccurrences(of: " PM", with: ""))
                            .font(.system(size: family == .systemSmall ? 7 : 9, weight: isActive ? .heavy : .semibold))
                            .foregroundStyle(isActive ? cyanAccent : primaryText)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, lift)
                }
            }

            // Text-only supplementary times bar (NO moon icons)
            Text("Imsak: \(entry.imsak) • Syuruk: \(entry.syuruk) • Dhuha: \(entry.dhuha)")
                .font(.system(size: family == .systemSmall ? 7.5 : 9.5, weight: .semibold))
                .foregroundStyle(secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            // Footer
            HStack {
                Label("KIBLAT: \(entry.qiblaLabel)", systemImage: "location.north.circle")
                    .font(.system(size: family == .systemSmall ? 7.5 : 9, weight: .semibold))
                    .foregroundStyle(primaryText)
                Spacer()
                Text("\(entry.dateMalayShort) • \(entry.hijriDate)")
                    .font(.system(size: family == .systemSmall ? 7 : 8.5, weight: .medium))
                    .foregroundStyle(goldAccent)
                    .lineLimit(1)
            }
        }
        .padding(12)
        .background(glassBackground)
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(LinearGradient(colors: [goldAccent.opacity(0.8), cyanAccent.opacity(0.85), goldAccent.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                .padding(3)
        )
    }

    @ViewBuilder
    private var glassBackground: some View {
        switch entry.themeMode {
        case "amoled":
            Color.black
        case "invisible":
            Color(red: 0.04, green: 0.08, blue: 0.14).opacity(0.42)
        case "light":
            LinearGradient(colors: [Color(red: 0.97, green: 0.98, blue: 0.99).opacity(0.85), Color(red: 0.91, green: 0.95, blue: 0.98).opacity(0.82)], startPoint: .top, endPoint: .bottom)
        default:
            if isLight {
                LinearGradient(colors: [Color(red: 0.97, green: 0.98, blue: 0.99).opacity(0.85), Color(red: 0.91, green: 0.95, blue: 0.98).opacity(0.82)], startPoint: .top, endPoint: .bottom)
            } else {
                LinearGradient(colors: [Color(red: 0.06, green: 0.10, blue: 0.17).opacity(0.84), Color(red: 0.03, green: 0.06, blue: 0.11).opacity(0.82)], startPoint: .top, endPoint: .bottom)
            }
        }
    }
}

struct MySolatWidget: Widget {
    let kind: String = "MySolatWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: MySolatTimelineProvider()) { entry in
            MySolatWidgetView(entry: entry)
        }
        .configurationDisplayName("MySolat Waktu Solat")
        .description("Lengkungan 5 waktu fardhu JAKIM, teks Imsak/Syuruk/Dhuha, Kiblat & tarikh Hijri.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
