import SwiftUI
import WidgetKit

/// WidgetKit SwiftUI untuk iPhone & iPad (MySolat v1.0.7)
/// - Lengkungan orbit 5 waktu fardhu SAHAJA (SUBUH, ZOHOR, ASAR, MAGHRIB, ISYAK)
/// - Menyerlahkan waktu solat SEMASA (bukan waktu seterusnya), selari dengan Android v1.0.7
/// - Imsak, Syuruk & Dhuha dipaparkan sebagai teks sahaja (tiada ikon bulan)
/// - Menyokong 5 mod kaca adaptif (Gelap, Auto, Cerah, Ultra-Lutsinar, AMOLED) & 8 pilihan warna aksen
/// - Menyokong saiz iPhone & iPad: Small (2x2), Medium (4x2), Large (4x4), ExtraLarge (iPad) & Lock Screen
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
    let currentIndex: Int
    let nextIndex: Int
    let countdownText: String
    let nowTime12h: String
    let themeMode: String
    let colorPreset: String
}

struct MySolatAccentPair {
    let primary: Color
    let secondary: Color
}

struct MySolatTimelineProvider: TimelineProvider {
    private let suiteName = "group.my.noorsolat.mysolat"

    func placeholder(in context: Context) -> MySolatWidgetEntry {
        loadEntry(for: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (MySolatWidgetEntry) -> Void) {
        completion(loadEntry(for: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MySolatWidgetEntry>) -> Void) {
        let now = Date()
        let base = loadEntry(for: now)

        // Jadualkan kemas kini setiap 15 minit DAN tepat pada setiap waktu solat masuk
        // supaya serlahan waktu semasa bertukar sendiri dengan tepat pada iPhone & iPad.
        var triggerDates: [Date] = [now]
        for step in 1...4 {
            if let dt = Calendar.current.date(byAdding: .minute, value: step * 15, to: now) {
                triggerDates.append(dt)
            }
        }
        let nowMs = now.timeIntervalSince1970 * 1000.0
        for prayer in base.prayers where prayer.epochMs > nowMs {
            let prayerDate = Date(timeIntervalSince1970: prayer.epochMs / 1000.0)
            if prayerDate.timeIntervalSince(now) <= 3600 * 6 {
                triggerDates.append(prayerDate)
            }
        }

        let sortedDates = Array(Set(triggerDates.map { Int($0.timeIntervalSince1970) }))
            .sorted()
            .map { Date(timeIntervalSince1970: TimeInterval($0)) }

        let entries = sortedDates.map { loadEntry(for: $0) }
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 15, to: now) ?? now.addingTimeInterval(900)
        completion(Timeline(entries: entries, policy: .after(nextRefresh)))
    }

    private func formatMalaysiaClock12h(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = TimeZone(identifier: "Asia/Kuala_Lumpur") ?? .current
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date)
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
        let colorPreset = d.string(forKey: "widget_color_preset") ?? "cyan_gold"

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

        // Waktu solat SEMASA = waktu fardhu terakhir yang sudah masuk
        // (selepas Isyak / sebelum Subuh => Isyak, selari dengan Android v1.0.7)
        var currentIdx = 4
        for idx in stride(from: prayers.count - 1, through: 0, by: -1) {
            if prayers[idx].epochMs > 0 && prayers[idx].epochMs <= nowMs {
                currentIdx = idx
                break
            }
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
            currentIndex: currentIdx,
            nextIndex: nextIdx,
            countdownText: countdown,
            nowTime12h: formatMalaysiaClock12h(now),
            themeMode: themeMode,
            colorPreset: colorPreset
        )
    }
}

struct OrbitalArcLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let left = CGPoint(x: rect.minX + rect.width * 0.08, y: rect.maxY * 0.80)
        let right = CGPoint(x: rect.maxX - rect.width * 0.08, y: rect.maxY * 0.80)
        let ctrl = CGPoint(x: rect.midX, y: rect.minY - rect.height * 0.15)
        path.move(to: left)
        path.addQuadCurve(to: right, control: ctrl)
        return path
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
        isLight ? Color(red: 0.28, green: 0.34, blue: 0.41) : Color(red: 0.65, green: 0.74, blue: 0.82)
    }

    private var accentPair: MySolatAccentPair {
        switch entry.colorPreset {
        case "emerald":
            return MySolatAccentPair(
                primary: isLight ? Color(red: 0.02, green: 0.59, blue: 0.41) : Color(red: 0.20, green: 0.83, blue: 0.60),
                secondary: isLight ? Color(red: 0.85, green: 0.47, blue: 0.02) : Color(red: 0.99, green: 0.83, blue: 0.30)
            )
        case "royal_gold":
            return MySolatAccentPair(
                primary: isLight ? Color(red: 0.71, green: 0.33, blue: 0.04) : Color(red: 0.99, green: 0.88, blue: 0.28),
                secondary: isLight ? Color(red: 0.85, green: 0.47, blue: 0.02) : Color(red: 0.96, green: 0.62, blue: 0.04)
            )
        case "ocean_blue":
            return MySolatAccentPair(
                primary: isLight ? Color(red: 0.01, green: 0.52, blue: 0.78) : Color(red: 0.22, green: 0.74, blue: 0.97),
                secondary: isLight ? Color(red: 0.15, green: 0.39, blue: 0.92) : Color(red: 0.58, green: 0.77, blue: 0.99)
            )
        case "madinah_teal":
            return MySolatAccentPair(
                primary: isLight ? Color(red: 0.05, green: 0.58, blue: 0.53) : Color(red: 0.18, green: 0.83, blue: 0.75),
                secondary: isLight ? Color(red: 0.08, green: 0.72, blue: 0.65) : Color(red: 0.60, green: 0.96, blue: 0.89)
            )
        case "plum_rose":
            return MySolatAccentPair(
                primary: isLight ? Color(red: 0.58, green: 0.20, blue: 0.92) : Color(red: 0.75, green: 0.52, blue: 0.99),
                secondary: isLight ? Color(red: 0.86, green: 0.15, blue: 0.47) : Color(red: 0.96, green: 0.45, blue: 0.71)
            )
        case "terracotta":
            return MySolatAccentPair(
                primary: isLight ? Color(red: 0.92, green: 0.35, blue: 0.05) : Color(red: 0.98, green: 0.57, blue: 0.24),
                secondary: isLight ? Color(red: 0.85, green: 0.47, blue: 0.02) : Color(red: 0.99, green: 0.83, blue: 0.30)
            )
        default: // cyan_gold & auto
            return MySolatAccentPair(
                primary: isLight ? Color(red: 0.03, green: 0.57, blue: 0.70) : Color(red: 0.40, green: 0.91, blue: 0.98),
                secondary: isLight ? Color(red: 0.85, green: 0.47, blue: 0.02) : Color(red: 0.99, green: 0.83, blue: 0.30)
            )
        }
    }

    private var cyanAccent: Color { accentPair.primary }
    private var goldAccent: Color { accentPair.secondary }

    private var isLargeLayout: Bool {
        if #available(iOS 15.0, *) {
            return family == .systemLarge || family == .systemExtraLarge
        }
        return family == .systemLarge
    }

    var body: some View {
        let next = entry.prayers[min(entry.nextIndex, entry.prayers.count - 1)]
        let current = entry.prayers[min(entry.currentIndex, entry.prayers.count - 1)]

        if #available(iOS 16.0, *), family == .accessoryRectangular {
            lockScreenBody(current: current, next: next)
        } else {
            homeScreenBody(current: current, next: next)
        }
    }

    @available(iOS 16.0, *)
    private func lockScreenBody(current: MySolatPrayerItem, next: MySolatPrayerItem) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 10))
                Text("SEMASA: \(current.label)")
                    .font(.system(size: 11, weight: .heavy))
                    .lineLimit(1)
            }
            Text("Seterusnya: \(next.label) • \(next.time)")
                .font(.system(size: 10, weight: .semibold))
                .lineLimit(1)
            Text("\(entry.zoneCode) • \(entry.countdownText)")
                .font(.system(size: 9, weight: .medium))
                .opacity(0.85)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func homeScreenBody(current: MySolatPrayerItem, next: MySolatPrayerItem) -> some View {
        VStack(spacing: isLargeLayout ? 10 : 6) {
            // Header
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Image(systemName: "moon.stars.fill")
                            .foregroundStyle(LinearGradient(colors: [cyanAccent, goldAccent], startPoint: .bottomLeading, endPoint: .topTrailing))
                            .font(.system(size: family == .systemSmall ? 11 : 14))
                        Text("WAKTU SOLAT")
                            .font(.system(size: family == .systemSmall ? 10 : 13, weight: .heavy))
                            .foregroundStyle(primaryText)
                            .lineLimit(1)
                    }
                    Text(family == .systemSmall ? "\(entry.zoneCode) • \(entry.hijriDate)" : "\(entry.zoneCode) • \(entry.zoneLocation) • \(entry.hijriDate)")
                        .font(.system(size: family == .systemSmall ? 8 : 10, weight: .medium))
                        .foregroundStyle(cyanAccent)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(family == .systemSmall ? "\(next.label) • \(next.time)" : "SETERUSNYA: \(next.label) • \(next.time)")
                        .font(.system(size: family == .systemSmall ? 8 : 10, weight: .bold))
                        .foregroundStyle(primaryText)
                        .lineLimit(1)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.white.opacity(isLight ? 0.55 : 0.12)))
                        .overlay(Capsule().stroke(LinearGradient(colors: [cyanAccent, goldAccent], startPoint: .leading, endPoint: .trailing), lineWidth: 1))
                    Text(entry.countdownText)
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundStyle(secondaryText)
                        .lineLimit(1)
                }
            }

            // 5-Node Orbital Arc (STRICTLY 5 OBLIGATORY PRAYERS, HIGHLIGHTS CURRENT PRAYER)
            ZStack {
                OrbitalArcLine()
                    .stroke(
                        LinearGradient(colors: [cyanAccent.opacity(0.85), goldAccent.opacity(0.95)], startPoint: .leading, endPoint: .trailing),
                        style: StrokeStyle(lineWidth: family == .systemSmall ? 1.5 : 2.2, lineCap: .round)
                    )
                    .frame(height: family == .systemSmall ? 34 : 46)
                    .padding(.top, family == .systemSmall ? 6 : 8)

                HStack(spacing: family == .systemSmall ? 2 : 4) {
                    ForEach(Array(entry.prayers.enumerated()), id: \.element.id) { idx, item in
                        let isActive = idx == entry.currentIndex
                        let lift: CGFloat = family == .systemSmall ? [11, 3, 0, 3, 11][idx] : [16, 5, 0, 5, 16][idx]
                        VStack(spacing: isActive ? 5 : 3) {
                            Text(item.label)
                                .font(.system(size: family == .systemSmall ? 6 : 8.5, weight: .bold))
                                .foregroundStyle(isActive ? primaryText : secondaryText)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                            ZStack {
                                if isActive {
                                    Circle()
                                        .fill(cyanAccent.opacity(0.18))
                                        .frame(width: family == .systemSmall ? 24 : 32, height: family == .systemSmall ? 24 : 32)
                                    Circle()
                                        .stroke(LinearGradient(colors: [cyanAccent, goldAccent], startPoint: .leading, endPoint: .trailing), lineWidth: 1.8)
                                        .frame(width: family == .systemSmall ? 21 : 28, height: family == .systemSmall ? 21 : 28)
                                }
                                Circle()
                                    .fill(
                                        item.isCoolMoon
                                            ? Color(red: 0.14, green: 0.22, blue: 0.34).opacity(isLight ? 0.9 : 0.95)
                                            : Color(red: 0.25, green: 0.18, blue: 0.08).opacity(isLight ? 0.85 : 0.92)
                                    )
                                    .frame(width: family == .systemSmall ? 15 : 20, height: family == .systemSmall ? 15 : 20)
                                Image(systemName: item.isCoolMoon ? "moon.fill" : "sun.max.fill")
                                    .font(.system(size: family == .systemSmall ? 8.5 : 11))
                                    .foregroundStyle(item.isCoolMoon ? Color(red: 0.78, green: 0.87, blue: 0.96) : goldAccent)
                            }
                            Text(item.time.replacingOccurrences(of: " AM", with: "").replacingOccurrences(of: " PM", with: ""))
                                .font(.system(size: family == .systemSmall ? 6.5 : 9, weight: isActive ? .heavy : .semibold))
                                .foregroundStyle(isActive ? cyanAccent : primaryText)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, lift)
                    }
                }
            }

            // Text-only supplementary times bar (NO moon icons)
            Text("Imsak: \(entry.imsak) • Syuruk: \(entry.syuruk) • Dhuha: \(entry.dhuha)")
                .font(.system(size: family == .systemSmall ? 7.5 : 9.5, weight: .semibold))
                .foregroundStyle(secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.white.opacity(isLight ? 0.45 : 0.08)))

            if isLargeLayout {
                // 2x2 Dashboard Sub-Cards (Large iPhone & ExtraLarge iPad)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    infoSubCard(title: "KIBLAT", value: entry.qiblaLabel, icon: "location.north.circle.fill", accent: cyanAccent)
                    infoSubCard(title: "TARIKH", value: "\(entry.dateMalayShort) • \(entry.hijriDate)", icon: "calendar", accent: goldAccent)
                    infoSubCard(title: "WAKTU SEMASA", value: "\(current.label) • \(entry.nowTime12h)", icon: "clock.fill", accent: cyanAccent)
                    infoSubCard(title: "SOLAT SETERUSNYA", value: "\(next.label) • \(next.time) \(entry.countdownText)", icon: "bell.badge.fill", accent: goldAccent)
                }
            } else {
                // Compact Footer
                HStack {
                    Label("KIBLAT: \(entry.qiblaLabel)", systemImage: "location.north.circle")
                        .font(.system(size: family == .systemSmall ? 7.5 : 9, weight: .semibold))
                        .foregroundStyle(primaryText)
                        .lineLimit(1)
                    Spacer()
                    Text(family == .systemSmall ? entry.nowTime12h : "\(entry.dateMalayShort) • \(entry.nowTime12h)")
                        .font(.system(size: family == .systemSmall ? 7.5 : 8.5, weight: .medium))
                        .foregroundStyle(goldAccent)
                        .lineLimit(1)
                }
            }
        }
        .padding(family == .systemSmall ? 10 : 12)
        .background(glassBackground)
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(LinearGradient(colors: [goldAccent.opacity(0.8), cyanAccent.opacity(0.85), goldAccent.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                .padding(3)
        )
    }

    private func infoSubCard(title: String, value: String, icon: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10))
                    .foregroundStyle(accent)
                Text(title)
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(secondaryText)
                    .lineLimit(1)
            }
            Text(value)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(primaryText)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(isLight ? 0.55 : 0.08)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(accent.opacity(0.32), lineWidth: 0.8))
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

    private var supportedWidgetFamilies: [WidgetFamily] {
        if #available(iOS 16.0, *) {
            return [.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge, .accessoryRectangular]
        } else if #available(iOS 15.0, *) {
            return [.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge]
        } else {
            return [.systemSmall, .systemMedium, .systemLarge]
        }
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: MySolatTimelineProvider()) { entry in
            if #available(iOS 17.0, *) {
                MySolatWidgetView(entry: entry)
                    .containerBackground(.clear, for: .widget)
            } else {
                MySolatWidgetView(entry: entry)
            }
        }
        .configurationDisplayName("MySolat Waktu Solat")
        .description("Lengkungan 5 waktu fardhu JAKIM (highlight waktu semasa), teks Imsak/Syuruk/Dhuha, Kiblat & tarikh Hijri.")
        .supportedFamilies(supportedWidgetFamilies)
        .disableContentMarginsIfAvailable()
    }
}

private extension WidgetConfiguration {
    func disableContentMarginsIfAvailable() -> some WidgetConfiguration {
        if #available(iOS 17.0, *) {
            return self.contentMarginsDisabled()
        } else {
            return self
        }
    }
}

@main
struct MySolatWidgetBundle: WidgetBundle {
    var body: some Widget {
        MySolatWidget()
    }
}
