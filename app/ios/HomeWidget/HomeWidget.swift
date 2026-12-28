import SwiftUI
import WidgetKit

/// The home-screen widget (#318): my next days of serving, drawn from what
/// the app last left (Shared/HomeWidgetData.swift).
@main
struct HomeWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "HomeWidget", provider: Provider()) { HomeWidgetView(shown: $0.shown) }
      .configurationDisplayName("name")
      .description("description")
      .supportedFamilies([.systemSmall, .systemMedium])
      // Its own, narrower than iOS 17's on the medium one.
      .contentMarginsDisabled()
  }
}

struct Entry: TimelineEntry {
  let date: Date
  let shown: HomeWidgetShown
}

struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> Entry { Entry(date: Date(), shown: sample) }

  func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
    completion(context.isPreview ? placeholder(in: context) : entries(try? HomeWidgetStore.shown()).first!)
  }

  /// One for each day until what it has is stale: the app has it made anew
  /// whenever there is something else to show. What cannot be read yet, the
  /// phone not unlocked since it started, is tried again.
  func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
    do {
      completion(Timeline(entries: entries(try HomeWidgetStore.shown()), policy: .never))
    } catch {
      completion(Timeline(entries: entries(nil), policy: .after(Date().addingTimeInterval(15 * 60))))
    }
  }

  private func entries(_ shown: Data?) -> [Entry] {
    guard let data = shown.flatMap(HomeWidgetData.init) else {
      // Never told anything, or cleared.
      return [Entry(date: Date(), shown: .message(.init(kind: .stale, text: words("open_app"))))]
    }
    var entries = [Entry(date: Date(), shown: data.shown(Date()))]
    while let turn = data.turns(after: entries.last!.date) {
      entries.append(Entry(date: turn, shown: data.shown(turn)))
    }
    return entries
  }

  /// In the phone's list of widgets.
  private var sample: HomeWidgetShown {
    let days = [("4", "sample_days_1"), ("11", "sample_days_2"), ("18", "sample_days_3")]
    return .days(
      church: nil,
      days.map { number, away in
        HomeWidgetShown.Day(
          title: words("sample_service"), duties: [words("sample_duty")], who: nil, link: nil, number: number,
          month: words("sample_month"), first: words("sample_date"), second: words(away), isToday: false,
          countdown: words(away), line: words("sample_line"), others: "", spoken: "")
      })
  }

  private func words(_ key: String) -> String { NSLocalizedString(key, comment: "") }
}

struct HomeWidgetView: View {
  let shown: HomeWidgetShown

  @Environment(\.widgetFamily) private var family
  @Environment(\.sizeCategory) private var sizeCategory

  /// The phone's text size, by what it does to the body text's.
  private var scale: CGFloat {
    let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(sizeCategory))
    return min(UIFontMetrics(forTextStyle: .body).scaledValue(for: 100, compatibleWith: traits) / 100, HomeWidgetSmall.largest)
  }

  var body: some View {
    GeometryReader { space in
      content(space.size).frame(width: space.size.width, height: space.size.height)
    }
    .widgetURL(url)
    .widgetBackground(Colors.surface)
  }

  /// 首頁, only by its path, but on the small one, all of which is a day.
  private var url: URL? {
    if case .days(_, let days) = shown, family == .systemSmall, let link = days[0].link { return link }
    return URL(string: "https://marthasit.com/home")
  }

  @ViewBuilder
  private func content(_ size: CGSize) -> some View {
    switch shown {
    case .message(let message):
      MessageView(
        kind: message.kind,
        lines: HomeWidgetSmall.message(
          message.text, note: message.note, width: size.width - 2 * MessageView.margin,
          height: size.height - 2 * MessageView.margin - MessageView.icon - MessageView.gap, scale: scale, measure: measured))
    case .days(let church, let days):
      if family == .systemSmall {
        SmallView(
          small: .fit(
            days[0], church: church, width: size.width - 2 * SmallView.margin, height: size.height - 2 * SmallView.margin,
            scale: scale, measure: measured)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(days[0].spoken)
      } else {
        MediumView(church: church, days: days, height: size.height, scale: scale)
      }
    }
  }
}

/// As Text draws it.
private func measured(_ text: String, _ size: CGFloat, _ bold: Bool, _ width: CGFloat) -> HomeWidgetSmall.Measured {
  let font = UIFont.systemFont(ofSize: size, weight: bold ? .bold : .regular)
  func bounds<S: StringProtocol>(_ text: S, _ width: CGFloat) -> CGSize {
    (String(text) as NSString).boundingRect(
      with: CGSize(width: width, height: .greatestFiniteMagnitude),
      options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil
    ).size
  }
  let line = bounds(text, .greatestFiniteMagnitude).height
  func breaks(_ c: Character) -> Bool { c.unicodeScalars.contains { (0x2E80...0x9FFF).contains($0.value) } }
  return .init(
    lines: max(1, Int((bounds(text, width).height / line).rounded())), lineHeight: line,
    whole: text.split(separator: " ").allSatisfy { $0.contains(where: breaks) || bounds($0, .greatestFiniteMagnitude).width <= width })
}

private struct SmallView: View {
  static let margin: CGFloat = 16

  let small: HomeWidgetSmall

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if let church = small.church { line(church, .regular).foregroundColor(Colors.secondary) }
      line(small.first, .bold).foregroundColor(Colors.accent).accented()
      line(small.second, .semibold).foregroundColor(Colors.secondary)
      Spacer(minLength: 0)
      ForEach(small.duties.indices, id: \.self) {
        line(small.duties[$0], .bold).foregroundColor(Colors.label)
      }
      if let others = small.others { line(others, .semibold).foregroundColor(Colors.label) }
      if let title = small.title { line(title, .regular).foregroundColor(Colors.secondary) }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(Self.margin)
  }

  private func line(_ line: HomeWidgetSmall.Line, _ bold: Font.Weight) -> some View {
    Text(line.text)
      .font(.system(size: line.size, weight: line.bold ? bold : .regular))
      .lineLimit(line.lines)
      .fixedSize(horizontal: false, vertical: true)
  }
}

private struct MediumView: View {
  let church: String?
  let days: [HomeWidgetShown.Day]
  let height: CGFloat
  let scale: CGFloat

  private static let margin: CGFloat = 11
  private static let gap: CGFloat = 6

  var body: some View {
    let name = church == nil ? 0 : 14 * max(1, scale) + Self.gap
    let room = height - 2 * Self.margin - name
    // As many as there is height for: larger text, fewer.
    let fitting = min(days.count, max(1, Int((room + Self.gap) / (33 * max(1, scale) + Self.gap))))
    let row = min(max(41, 33 * scale), (room + Self.gap) / CGFloat(fitting) - Self.gap)
    VStack(alignment: .leading, spacing: 0) {
      if let church = church {
        Text(church).font(.system(size: HomeWidgetSmall.sized(11, scale), weight: .semibold)).foregroundColor(Colors.secondary).lineLimit(1)
          .frame(height: name - Self.gap)
          .padding(.bottom, Self.gap)
      }
      VStack(spacing: fitting == 3 ? Self.gap : 2 * Self.gap) {
        ForEach(0..<fitting, id: \.self) { index in
          if let link = days[index].link {
            Link(destination: link) { DayRow(day: days[index], height: row, scale: scale) }
          } else {
            DayRow(day: days[index], height: row, scale: scale)
          }
        }
      }
      .frame(maxHeight: .infinity)
    }
    .padding(.vertical, Self.margin)
    .padding(.horizontal, 14)
  }
}

private struct DayRow: View {
  let day: HomeWidgetShown.Day
  let height: CGFloat
  let scale: CGFloat

  var body: some View {
    HStack(spacing: 10) {
      RenderingMode { tinted in
        // Tinted, every color is one: today's is told by its countdown.
        let today = day.isToday && !tinted
        VStack(spacing: 0) {
          Text(day.month).font(.system(size: 11)).foregroundColor(today ? Colors.onAccent : Colors.secondary)
          Text(day.number).font(.system(size: 17, weight: .bold)).foregroundColor(today ? Colors.onAccent : Colors.label)
            .accented()
        }
        .lineLimit(1)
        .frame(width: 44, height: height)
        .background(
          RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(today ? Colors.accent : tinted ? Color.primary.opacity(0.15) : Colors.fill))
      }
      VStack(alignment: .leading, spacing: 0) {
        Text(day.title).font(.system(size: 15 * scale, weight: .bold)).foregroundColor(Colors.label)
        Text(day.line).font(.system(size: HomeWidgetSmall.sized(12, scale))).foregroundColor(Colors.secondary)
      }
      .lineLimit(1)
      .frame(maxWidth: .infinity, alignment: .leading)
      Text(day.countdown).font(.system(size: HomeWidgetSmall.sized(12, scale))).foregroundColor(Colors.secondary).lineLimit(1).fixedSize()
    }
    .frame(height: height)
    .contentShape(Rectangle())
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(day.spoken)
  }
}

private struct MessageView: View {
  static let margin: CGFloat = 12
  static let icon: CGFloat = 28
  static let gap: CGFloat = 4

  let kind: HomeWidgetShown.Kind
  let lines: (text: HomeWidgetSmall.Line, note: HomeWidgetSmall.Line?)

  private var image: String {
    switch kind {
    case .empty: return "empty"
    case .signedOut: return "signed_out"
    case .noChurch: return "no_church"
    case .stale: return "stale"
    }
  }

  var body: some View {
    VStack(spacing: Self.gap) {
      Image(image).resizable().renderingMode(.template).foregroundColor(Colors.secondary).frame(width: Self.icon, height: Self.icon)
        .accessibilityHidden(true)
      Text(lines.text.text).font(.system(size: lines.text.size, weight: .bold)).foregroundColor(Colors.label)
        .lineLimit(lines.text.lines)
      if let note = lines.note {
        Text(note.text).font(.system(size: note.size)).foregroundColor(Colors.secondary).lineLimit(note.lines)
      }
    }
    .multilineTextAlignment(.center)
    .padding(Self.margin)
  }
}

/// Whether iOS draws it in one color, as the home screen may ask from iOS 18
/// on.
private struct RenderingMode<Content: View>: View {
  @ViewBuilder let content: (_ tinted: Bool) -> Content

  var body: some View {
    if #available(iOS 16.0, *) {
      Reading(content: content)
    } else {
      content(false)
    }
  }

  @available(iOS 16.0, *)
  private struct Reading: View {
    @Environment(\.widgetRenderingMode) private var mode
    let content: (Bool) -> Content

    var body: some View { content(mode != .fullColor) }
  }
}

/// The app's own (tokens.dart).
private enum Colors {
  static let surface = color(0xFFFFFF, dark: 0x1C1C1E)
  static let label = color(0x000000, dark: 0xFFFFFF)
  static let secondary = color(0x5C5C62, dark: 0xAEAEB2)
  static let fill = color(0xE9E9EE, dark: 0x2C2C2E)
  static let accent = color(0x1F5FD1, dark: 0x6EA2FF)
  static let onAccent = color(0xFFFFFF, dark: 0x00194A)

  private static func color(_ light: Int, dark: Int) -> Color {
    Color(
      UIColor {
        let hex = $0.userInterfaceStyle == .dark ? dark : light
        return UIColor(
          red: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
      })
  }
}

extension View {
  /// In the accent color where the home screen is tinted.
  @ViewBuilder
  fileprivate func accented() -> some View {
    if #available(iOS 16.0, *) {
      widgetAccentable()
    } else {
      self
    }
  }

  /// From iOS 17 on the phone takes it away where it has its own.
  @ViewBuilder
  fileprivate func widgetBackground(_ color: Color) -> some View {
    if #available(iOS 17.0, *) {
      containerBackground(color, for: .widget)
    } else {
      background(color)
    }
  }
}
