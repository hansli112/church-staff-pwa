import Foundation

/// What the home-screen widget shows, at one time.
enum HomeWidgetShown: Equatable {
  enum Kind { case empty, signedOut, noChurch, stale }

  struct Message: Equatable {
    let kind: Kind
    let text: String
    var note: String?
  }

  struct Day: Equatable {
    let title: String
    let duties: [String]
    let who: String?
    /// The day's page, or 首頁.
    let link: URL?
    let number: String
    let month: String
    /// The day and how far off it is, what matters more first.
    let first: String
    let second: String
    let isToday: Bool
    let countdown: String
    /// All but the title and the countdown, in one line.
    let line: String
    /// Those besides the first.
    let others: String
    /// All of it, read out.
    let spoken: String
  }

  case message(Message)
  /// The church's name only where there is another.
  case days(church: String?, [Day])
}

/// What the app last gave the home-screen widget
/// (features/home/home_widget.dart), and what of it shows when: the app is
/// not there as the days go by. As HomeWidgetData.kt, which has the same
/// tests.
struct HomeWidgetData {
  private struct Given: Decodable {
    let state: String
    let message: String
  }

  private struct Services: Decodable {
    struct Stale: Decodable {
      let message: String
      let note: String
    }
    struct Church: Decodable {
      let name: String?
    }
    struct Words: Decodable {
      let today: String
      let tomorrow: String
      let inDays: String
      let separator: String
      let moreDuties: String
      let otherDuties: String
    }
    struct Day: Decodable {
      let day: DayNumber
      let month: String
      let weekday: String
      let date: String
      let short: String
    }
    struct Service: Decodable {
      let title: String
      let duties: [String]
      let who: String?
      let link: String
      let days: [Day]
    }

    let zone: String
    let updated: DayNumber
    let stale: Stale
    let church: Church
    let text: Words
    let services: [Service]
  }

  /// Days counted from one another, whatever the clocks do in between.
  private struct DayNumber: Decodable {
    let number: Int
    let ofMonth: Int

    init(year: Int, month: Int, day: Int) {
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = TimeZone(secondsFromGMT: 0)!
      let date = calendar.date(from: DateComponents(year: year, month: month, day: day))!
      number = Int((date.timeIntervalSince1970 / 86_400).rounded(.down))
      ofMonth = day
    }

    init(from decoder: Decoder) throws {
      let text = try decoder.singleValueContainer().decode(String.self)
      let parts = text.split(separator: "-").map { Int($0) }
      guard parts.count == 3, let year = parts[0], let month = parts[1], let day = parts[2] else {
        throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: text))
      }
      self.init(year: year, month: month, day: day)
    }
  }

  /// homeWidgetGoodFor in Dart.
  private static let goodFor = 14
  private static let dot = " · "

  private let message: HomeWidgetShown.Message
  private let services: Services?
  private let calendar: Calendar

  /// Nil for nothing, and for what it cannot read.
  init?(_ data: Data) {
    let json = JSONDecoder()
    guard let given = try? json.decode(Given.self, from: data) else { return nil }
    let kinds: [String: HomeWidgetShown.Kind] = ["services": .empty, "signedOut": .signedOut, "noChurch": .noChurch]
    guard let kind = kinds[given.state] else { return nil }
    message = .init(kind: kind, text: given.message)
    services = kind == .empty ? try? json.decode(Services.self, from: data) : nil
    if kind == .empty && services == nil { return nil }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = services.flatMap { TimeZone(identifier: $0.zone) } ?? .current
    self.calendar = calendar
  }

  func shown(_ now: Date) -> HomeWidgetShown {
    guard let services = services else { return .message(message) }
    let today = self.today(now)
    if today - services.updated.number > Self.goodFor {
      return .message(.init(kind: .stale, text: services.stale.message, note: services.stale.note))
    }
    let days = services.services.compactMap { service in
      service.days.first { $0.day.number >= today }.map {
        day(service, $0, services.text, away: $0.day.number - today)
      }
    }
    if days.isEmpty { return .message(message) }
    let church = services.church.name
    return .days(church: church, Array(days.prefix(church == nil ? 3 : 2)))
  }

  private func day(_ service: Services.Service, _ day: Services.Day, _ text: Services.Words, away: Int) -> HomeWidgetShown.Day {
    let countdown: String
    switch away {
    case 0: countdown = text.today
    case 1: countdown = text.tomorrow
    default: countdown = text.inDays.replacingOccurrences(of: "{days}", with: "\(away)")
    }
    let duties = service.duties
    let named = duties.prefix(2).joined(separator: text.separator)
    var served: String? = named.isEmpty ? nil : named
    if duties.count > 2 {
      served = text.moreDuties
        .replacingOccurrences(of: "{count}", with: "\(duties.count)")
        .replacingOccurrences(of: "{others}", with: "\(duties.count - 2)")
        .replacingOccurrences(of: "{names}", with: named)
    }
    let when = away >= 2 ? countdown : service.who == nil ? day.date : day.short
    return .init(
      title: service.title,
      duties: duties,
      who: service.who,
      link: URL(string: service.link),
      number: "\(day.day.ofMonth)",
      month: day.month,
      first: away < 2 ? countdown : day.date,
      second: [service.who, when].compactMap { $0 }.joined(separator: Self.dot),
      isToday: away == 0,
      countdown: countdown,
      line: [day.weekday, served, service.who].compactMap { $0 }.joined(separator: Self.dot),
      others: text.otherDuties.replacingOccurrences(of: "{count}", with: "\(duties.count - 1)"),
      spoken: ([countdown, day.date, service.title, service.who].compactMap { $0 } + duties).joined(separator: ", ")
    )
  }

  /// When it next shows another day: the church's midnight, until it is
  /// stale.
  func turns(after now: Date) -> Date? {
    guard let services = services, today(now) - services.updated.number <= Self.goodFor else { return nil }
    // Where midnight is skipped, the hour after.
    return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)).map(calendar.startOfDay(for:))
  }

  private func today(_ now: Date) -> Int {
    let day = calendar.dateComponents([.year, .month, .day], from: now)
    return DayNumber(year: day.year!, month: day.month!, day: day.day!).number
  }
}

/// Where the app leaves it for the widget: in the App Group, the one place
/// both can reach.
enum HomeWidgetStore {
  private static var file: URL? {
    FileManager.default
      .containerURL(forSecurityApplicationGroupIdentifier: "group.app.marthasit")?
      .appendingPathComponent("HomeWidget.json")
  }

  /// Nil for nothing. Fails where there is something it cannot read, as
  /// before the phone is first unlocked.
  static func shown() throws -> Data? {
    guard let file = file else { throw CocoaError(.fileNoSuchFile) }
    return try read(file)
  }

  static func read(_ file: URL) throws -> Data? {
    do {
      return try Data(contentsOf: file)
    } catch CocoaError.fileReadNoSuchFile {
      return nil
    }
  }

  /// `data` in place of what there was, empty for nothing.
  static func show(_ data: Data) throws {
    guard var file = file else { throw CocoaError(.fileNoSuchFile) }
    if data.isEmpty {
      if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
      return
    }
    try data.write(to: file, options: .atomic)
    // Not backed up: another phone's own app says what is on it.
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try? file.setResourceValues(values)
  }
}
