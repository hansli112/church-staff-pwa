import QuickLook
import UniformTypeIdentifiers
import XCTest

@testable import Runner

/// What the share extension takes, and as what.
final class SharedFileKindTests: XCTestCase {
  private let ole = Data([0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1])
  private let zip = Data([0x50, 0x4B, 3, 4, 20, 0])

  func testKindByType() {
    let expected: [(String, SharedFileKind?)] = [
      ("pdf", .pdf), ("doc", .doc), ("docx", .docx), ("xls", .xls), ("xlsx", .xlsx),
      ("pptx", nil), ("ppt", nil), ("txt", nil), ("csv", nil), ("zip", nil), ("jpg", nil),
    ]
    for (name, kind) in expected {
      let type = UTType(filenameExtension: name)!
      XCTAssertEqual(SharedFileKind.of { type.conforms(to: UTType($0)!) }, kind, name)
    }
  }

  func testWhatIsInItMustBeWhatItSays() {
    XCTAssertTrue(SharedFileKind.pdf.opens(Data("%PDF-1.7".utf8)))
    // Readers look for the header in the first 1024 bytes.
    XCTAssertTrue(SharedFileKind.pdf.opens(Data(count: 500) + Data("%PDF-1.7".utf8)))
    XCTAssertFalse(SharedFileKind.pdf.opens(Data("<html>".utf8)))
    XCTAssertTrue(SharedFileKind.xlsx.opens(zip))
    XCTAssertTrue(SharedFileKind.xlsx.opens(ole), "one with a password")
    XCTAssertTrue(SharedFileKind.xls.opens(ole))
    XCTAssertFalse(SharedFileKind.xls.opens(Data("<html>".utf8)))
    XCTAssertFalse(SharedFileKind.doc.opens(Data()))
  }

  func testName() {
    XCTAssertEqual(SharedFileKind.xlsx.name("服事表.XLSX", "tmp.xlsx"), "服事表.XLSX")
    XCTAssertEqual(SharedFileKind.xlsx.name("服事表", "服事表.xlsx"), "服事表.xlsx")
    XCTAssertEqual(SharedFileKind.xlsx.name("服事表", nil), "服事表.xlsx")
    XCTAssertEqual(SharedFileKind.pdf.name(nil, nil), "file.pdf")
  }

  func testMost() {
    XCTAssertEqual(SharedFileKind.pdf.most, 20 * 1024 * 1024)
    XCTAssertEqual(SharedFileKind.docx.most, 10 * 1024 * 1024)
  }

  /// The rule in the extension's Info.plist, on what an app shares.
  func testActivationRule() throws {
    let plist = Bundle.main.builtInPlugInsURL!.appendingPathComponent("ShareExtension.appex/Info.plist")
    let info = try XCTUnwrap(NSDictionary(contentsOf: plist))
    let rule = try XCTUnwrap(info.value(forKeyPath: "NSExtension.NSExtensionAttributes.NSExtensionActivationRule") as? String)
    let predicate = NSPredicate(format: rule)
    func offered(_ names: String...) -> Bool {
      let attachments = names.map { ["registeredTypeIdentifiers": [UTType(filenameExtension: $0)!.identifier]] }
      return predicate.evaluate(with: ["extensionItems": [["attachments": attachments]]])
    }
    for one in ["pdf", "doc", "docx", "xls", "xlsx", "jpg", "heic", "png"] { XCTAssertTrue(offered(one), one) }
    for one in ["pptx", "ppt", "txt", "csv", "zip", "mp4"] { XCTAssertFalse(offered(one), one) }
    XCTAssertTrue(offered("pdf", "xlsx"))
    XCTAssertTrue(offered("jpg", "pdf"))
    XCTAssertTrue(offered("jpg", "jpg", "jpg", "jpg"))
  }
}

/// What the home-screen widget shows, on which day, as HomeWidgetDataTest.kt.
final class HomeWidgetDataTests: XCTestCase {
  /// As features/home/home_widget.dart writes it.
  private func json(_ services: String, church: String = "null") -> String {
    """
    {"state":"services","message":"接下來沒有你的服事","zone":"Asia/Taipei","updated":"2026-12-28",
     "stale":{"message":"打開 App 更新服事","note":"上次更新：12月28日"},
     "church":{"id":"grace","name":\(church)},
     "text":{"today":"今天","tomorrow":"明天","inDays":"{days} 天後","separator":"、","moreDuties":"{names}等 {count} 項","otherDuties":"另有 {count} 項"},
     "services":[\(services)]}
    """
  }

  private func service(_ days: String..., title: String = "主日崇拜", duties: String = "\"司琴\"", who: String = "null") -> String {
    let days = days.map { day -> String in
      let month = Int(day.split(separator: "-")[1])!
      return "{\"day\":\"\(day)\",\"month\":\"\(month)月\",\"weekday\":\"週日\",\"date\":\"\(day) 週日\",\"short\":\"\(day.suffix(2))日\"}"
    }
    return """
      {"title":"\(title)","duties":[\(duties)],"who":\(who),"link":"https://marthasit.com/c/grace?to=%2Frosters",
       "days":[\(days.joined(separator: ","))]}
      """
  }

  private func at(_ time: String) -> Date { ISO8601DateFormatter().date(from: time)! }

  private func read(_ json: String) throws -> HomeWidgetData { try XCTUnwrap(HomeWidgetData(Data(json.utf8))) }

  private func days(_ json: String, _ time: String) throws -> [HomeWidgetShown.Day] {
    guard case .days(_, let days) = try read(json).shown(at(time)) else {
      XCTFail("no days")
      return []
    }
    return days
  }

  func testHowFarOffADayIsInTheChurchsTimeZone() throws {
    let data = json(service("2027-01-03"))
    XCTAssertEqual(try days(data, "2026-12-28T09:00:00+08:00").map(\.countdown), ["6 天後"])
    XCTAssertEqual(try days(data, "2027-01-02T23:59:00+08:00").map(\.countdown), ["明天"])
    let today = try days(data, "2027-01-02T16:00:00Z")
    XCTAssertEqual(today.map(\.countdown), ["今天"])
    XCTAssertEqual(today.map(\.isToday), [true])
    XCTAssertEqual(today.map(\.number), ["3"])
    XCTAssertEqual(today.map(\.month), ["1月"])
    XCTAssertEqual(today.map(\.link), [URL(string: "https://marthasit.com/c/grace?to=%2Frosters")])
  }

  func testADayPastIsGoneAndTheNextTakesItsPlace() throws {
    let data = json(["2026-12-29", "2026-12-30", "2027-01-03", "2027-01-10"].map { service($0, title: $0) }.joined(separator: ","))
    XCTAssertEqual(try days(data, "2026-12-29T23:59:00+08:00").map(\.title), ["2026-12-29", "2026-12-30", "2027-01-03"])
    XCTAssertEqual(try days(data, "2026-12-30T00:00:00+08:00").map(\.title), ["2026-12-30", "2027-01-03", "2027-01-10"])
    XCTAssertEqual(
      try read(json(service("2026-12-29"))).shown(at("2026-12-30T00:00:00+08:00")),
      .message(.init(kind: .empty, text: "接下來沒有你的服事")))
  }

  func testAnEventOverDaysIsOnTheFirstStillAhead() throws {
    let data = json(service("2026-12-29", "2026-12-30"))
    XCTAssertEqual(try days(data, "2026-12-28T09:00:00+08:00").map(\.number), ["29"])
    XCTAssertEqual(try days(data, "2026-12-30T09:00:00+08:00").map(\.countdown), ["今天"])
  }

  func testWhatIsServedInOneLine() throws {
    func line(_ duties: String, _ who: String = "null") throws -> [String] {
      try days(json(service("2027-01-03", duties: duties, who: who)), "2026-12-28T09:00:00+08:00").map(\.line)
    }
    XCTAssertEqual(try line("\"司琴\""), ["週日 · 司琴"])
    XCTAssertEqual(try line("\"司琴\",\"招待\"", "\"王小明\""), ["週日 · 司琴、招待 · 王小明"])
    XCTAssertEqual(try line("\"司琴\",\"招待\",\"音控\""), ["週日 · 司琴、招待等 3 項"])
    XCTAssertEqual(try line(""), ["週日"])
  }

  func testTheDayAndHowFarOffWhatMattersMoreFirst() throws {
    func lines(_ time: String, _ who: String = "null") throws -> [String] {
      try days(json(service("2027-01-03", who: who)), time).flatMap { [$0.first, $0.second] }
    }
    XCTAssertEqual(try lines("2026-12-28T09:00:00+08:00"), ["2027-01-03 週日", "6 天後"])
    XCTAssertEqual(try lines("2027-01-02T09:00:00+08:00"), ["明天", "2027-01-03 週日"])
    XCTAssertEqual(try lines("2027-01-03T09:00:00+08:00"), ["今天", "2027-01-03 週日"])
    XCTAssertEqual(try lines("2026-12-28T09:00:00+08:00", "\"王小明\""), ["2027-01-03 週日", "王小明 · 6 天後"])
    XCTAssertEqual(try lines("2027-01-03T09:00:00+08:00", "\"王小明\""), ["今天", "王小明 · 03日"])
  }

  func testWithTheChurchsNameThereIsRoomForTwo() throws {
    let data = json(["2026-12-29", "2026-12-30", "2027-01-03"].map { service($0) }.joined(separator: ","), church: "\"恩典之家\"")
    guard case .days(let church, let days) = try read(data).shown(at("2026-12-28T09:00:00+08:00")) else { return XCTFail() }
    XCTAssertEqual(church, "恩典之家")
    XCTAssertEqual(days.count, 2)
  }

  func testOver14DaysOldItAsksForTheAppToBeOpened() throws {
    let data = json(service("2027-01-31"))
    XCTAssertEqual(try days(data, "2027-01-11T23:59:00+08:00").map(\.countdown), ["20 天後"])
    XCTAssertEqual(
      try read(data).shown(at("2027-01-12T00:00:00+08:00")),
      .message(.init(kind: .stale, text: "打開 App 更新服事", note: "上次更新：12月28日")))
  }

  func testItTurnsAtTheChurchsMidnightUntilItIsStale() throws {
    let data = try read(json(service("2027-01-31")))
    XCTAssertEqual(data.turns(after: at("2026-12-28T09:00:00+08:00")), at("2026-12-29T00:00:00+08:00"))
    XCTAssertEqual(data.turns(after: at("2026-12-29T00:00:00+08:00")), at("2026-12-30T00:00:00+08:00"))
    XCTAssertEqual(data.turns(after: at("2027-01-11T09:00:00+08:00")), at("2027-01-12T00:00:00+08:00"))
    XCTAssertNil(data.turns(after: at("2027-01-12T00:00:00+08:00")))
  }

  func testAClockTurnedOnAnHourAtMidnight() throws {
    // Lebanon, 2026-03-29: 00:00 is 01:00.
    let data = try read(
      json(service("2026-04-05"))
        .replacingOccurrences(of: "Asia/Taipei", with: "Asia/Beirut")
        .replacingOccurrences(of: "2026-12-28", with: "2026-03-27"))
    let turn = try XCTUnwrap(data.turns(after: at("2026-03-28T12:00:00+02:00")))
    XCTAssertEqual(turn, at("2026-03-28T22:00:00Z"))
    guard case .days(_, let days) = data.shown(turn) else { return XCTFail() }
    XCTAssertEqual(days.map(\.countdown), ["7 天後"])
  }

  func testSignedOutAndNoChurch() throws {
    let out = try read(#"{"state":"signedOut","message":"登入後查看你的服事"}"#)
    XCTAssertEqual(out.shown(Date()), .message(.init(kind: .signedOut, text: "登入後查看你的服事")))
    XCTAssertNil(out.turns(after: Date()))
    let none = try read(#"{"state":"noChurch","message":"打開 App 加入教會"}"#)
    XCTAssertEqual(none.shown(Date()), .message(.init(kind: .noChurch, text: "打開 App 加入教會")))
  }

  func testNothingOfWhatItCannotRead() {
    for data in ["", "{", "[]", "{}", #"{"state":"later"}"#, json("{}"), json(service("soon-01-03"))] {
      XCTAssertNil(HomeWidgetData(Data(data.utf8)), data)
    }
  }
}

/// The small home-screen widget's lines, at 158 × 158 less its margins, as
/// HomeWidgetSmallTest.kt.
final class HomeWidgetSmallTests: XCTestCase {
  private typealias Line = HomeWidgetSmall.Line

  /// A letter is half as wide as a character, lines are 1.2 high.
  private let measure: HomeWidgetSmall.Measure = { text, size, _, width in
    func letter(_ c: Character) -> Bool { c.unicodeScalars.allSatisfy { $0.value < 0x2000 } }
    func wide<S: StringProtocol>(_ text: S) -> CGFloat { text.reduce(0) { $0 + (letter($1) ? 0.5 : 1) } * size }
    return .init(
      lines: max(1, Int((wide(text) / width).rounded(.up))), lineHeight: size * 1.2,
      whole: !text.split(separator: " ").contains { $0.allSatisfy(letter) && wide($0) > width })
  }

  private func day(_ duties: String..., title: String = "青年崇拜", who: String? = nil, second: String = "5 天後") -> HomeWidgetShown.Day {
    .init(
      title: title, duties: duties, who: who, link: nil, number: "21", month: "11月", first: "11月21日 週六",
      second: second, isToday: false, countdown: "5 天後", line: "", others: "另有 \(duties.count - 1) 項", spoken: "")
  }

  private func fit(_ day: HomeWidgetShown.Day, church: String? = nil, scale: CGFloat = 1) -> HomeWidgetSmall {
    .fit(day, church: church, width: 126, height: 126, scale: scale, measure: measure)
  }

  private func lines(_ small: HomeWidgetSmall) -> [Line] {
    [small.church, small.first, small.second, small.others, small.title].compactMap { $0 } + small.duties
  }

  private func height(_ small: HomeWidgetSmall) -> CGFloat {
    lines(small)
      .reduce(0) { $0 + CGFloat(min(measure($1.text, $1.size, $1.bold, 126).lines, $1.lines)) * $1.size * 1.2 }
  }

  func testWhatIsServedIsTheLargestThatFits() {
    XCTAssertEqual(
      fit(day("敬拜主領")),
      HomeWidgetSmall(
        church: nil, first: Line(text: "11月21日 週六", size: 17, bold: true), second: Line(text: "5 天後", size: 13),
        duties: [Line(text: "敬拜主領", size: 30, bold: true)], others: nil, title: Line(text: "青年崇拜", size: 14, lines: 2)))
    XCTAssertEqual(fit(day("敬拜主領人")).duties, [Line(text: "敬拜主領人", size: 24, bold: true)])
    XCTAssertEqual(fit(day("投影直播與音控支援")).duties, [Line(text: "投影直播與音控支援", size: 22, lines: 2, bold: true)])
  }

  func testALongWordIsNotBroken() {
    XCTAssertEqual(fit(day("Lobpreisleitung")).duties, [Line(text: "Lobpreisleitung", size: 16, lines: 2, bold: true)])
  }

  func testTwoEachOnALineAndMoreAreCounted() {
    XCTAssertEqual(
      fit(day("敬拜主領", "司琴")).duties,
      [Line(text: "敬拜主領", size: 22, bold: true), Line(text: "司琴", size: 22, bold: true)])
    XCTAssertNil(fit(day("敬拜主領", "司琴")).others)
    let three = fit(day("敬拜主領", "司琴", "招待"))
    XCTAssertEqual(three.duties, [Line(text: "敬拜主領", size: 22, bold: true)])
    XCTAssertEqual(three.others, Line(text: "另有 2 項", size: 15, bold: true))
    let long = fit(day("司琴", "投影直播與音控支援"))
    XCTAssertEqual(long.duties.map(\.text), ["司琴"])
    XCTAssertEqual(long.others?.text, "另有 1 項")
  }

  func testNoDutyNamedItIsTheService() {
    let small = fit(day())
    XCTAssertEqual(small.duties.map(\.text), ["青年崇拜"])
    XCTAssertNil(small.title)
  }

  func testTooHighTheServiceGoesOnOneLine() {
    let small = fit(day("投影直播與音控支援", title: "兒童主日學暨青少年聯合崇拜", who: "歐陽小美歐陽小美", second: "歐陽小美歐陽小美 · 41 天後"))
    XCTAssertEqual(small.title?.lines, 1)
    XCTAssertEqual(small.second.lines, 2)
    XCTAssertEqual(small.duties.map(\.lines), [2])
    XCTAssertLessThanOrEqual(height(small), 126)
  }

  func testAtAnyTextSizeItAllFits() {
    for scale in [0.85, 1, 1.3, 2] {
      let small = fit(
        day("投影直播與音控支援", "司琴", title: "兒童主日學暨青少年聯合崇拜", who: "歐陽小美", second: "歐陽小美 · 41 天後"),
        church: "恩典之家", scale: scale)
      XCTAssertLessThanOrEqual(height(small), 126, "\(scale)")
    }
    XCTAssertEqual(fit(day("司琴"), scale: 1.3).duties[0].size, 39, accuracy: 0.01)
  }

  private var crowded: HomeWidgetShown.Day {
    day(
      "投影直播與音控支援", "司琴", "招待", title: "兒童主日學暨青少年聯合崇拜", who: "歐陽小美歐陽小美",
      second: "歐陽小美歐陽小美 · 41 天後")
  }

  func testNothingIsUnder11AndNoNameIsCut() {
    for scale in [0.5, 0.85, 1, 1.3, 2] {
      let small = fit(crowded, church: "竹溪恩典之家教會", scale: scale)
      for line in lines(small) { XCTAssertGreaterThanOrEqual(line.size, 11, "\(scale): \(line)") }
      XCTAssertLessThanOrEqual(height(small), 126, "\(scale)")
      XCTAssertLessThanOrEqual(measure(small.second.text, small.second.size, true, 126).lines, small.second.lines, "\(scale)")
    }
  }

  func testTheLowestThereIsStillHoldsIt() {
    let small = HomeWidgetSmall.fit(
      day("投影直播與音控支援", "司琴", who: "歐陽小美歐陽小美", second: "歐陽小美歐陽小美 · 41 天後"), church: "恩典之家",
      width: 78, height: 78, scale: 1, measure: measure)
    let height = lines(small).reduce(0) {
      $0 + CGFloat(min(measure($1.text, $1.size, $1.bold, 78).lines, $1.lines)) * $1.size * 1.2
    }
    XCTAssertLessThanOrEqual(height, 78)
    XCTAssertTrue(lines(small).allSatisfy { $0.size >= 11 })
  }

  func testTooHighTheChurchGoesBeforeTheRestIsSmall() {
    XCTAssertEqual(fit(day("司琴"), church: "恩典之家").church?.text, "恩典之家")
    let small = fit(crowded, church: "竹溪恩典之家教會")
    XCTAssertNil(small.church)
    XCTAssertGreaterThanOrEqual(small.duties[0].size, 17)
  }

  func testAMessageIsNotUnder11Either() {
    func fit(_ scale: CGFloat, _ note: String? = "上次更新：12月28日") -> (text: Line, note: Line?) {
      HomeWidgetSmall.message("打開 App 更新服事", note: note, width: 134, height: 94, scale: scale, measure: measure)
    }
    XCTAssertEqual(fit(1).text, Line(text: "打開 App 更新服事", size: 15, bold: true))
    XCTAssertEqual(fit(1).note, Line(text: "上次更新：12月28日", size: 12))
    XCTAssertNil(fit(1, nil).note)
    for scale in [0.5, 1.4, 2] as [CGFloat] {
      let (text, note) = fit(scale)
      XCTAssertGreaterThanOrEqual(text.size, 11)
      XCTAssertGreaterThanOrEqual(note!.size, 11)
      XCTAssertEqual(note!.lines, 1)
    }
    // Too long for a line: on two, not cut nor smaller.
    let long = fit(1, "Zuletzt aktualisiert: 28. Dezember").note!
    XCTAssertEqual(long.lines, 2)
    XCTAssertGreaterThanOrEqual(long.size, 11)
  }
}

final class HomeWidgetStoreTests: XCTestCase {
  func testNoFileIsNothingAndOneThatCannotBeReadIsNot() throws {
    let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    XCTAssertNil(try HomeWidgetStore.read(file))
    try Data("{}".utf8).write(to: file)
    defer { try? FileManager.default.removeItem(at: file) }
    XCTAssertEqual(try HomeWidgetStore.read(file), Data("{}".utf8))
    // As before the phone is first unlocked.
    try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: file.path)
    XCTAssertThrowsError(try HomeWidgetStore.read(file))
  }
}
