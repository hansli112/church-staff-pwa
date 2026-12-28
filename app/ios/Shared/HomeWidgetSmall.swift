import CoreGraphics

/// The small widget's lines and their sizes, so that they fit: what is
/// served is the largest, the day over it, the 聚會 under. As
/// HomeWidgetSmall.kt, which has the same tests.
struct HomeWidgetSmall: Equatable {
  struct Line: Equatable {
    let text: String
    let size: CGFloat
    var lines = 1
    var bold = false
  }

  /// `whole`: no word is broken over two lines.
  struct Measured {
    let lines: Int
    let lineHeight: CGFloat
    let whole: Bool
  }

  /// Measures a text, in one size and weight, in a width.
  typealias Measure = (_ text: String, _ size: CGFloat, _ bold: Bool, _ width: CGFloat) -> Measured

  let church: Line?
  let first: Line
  let second: Line
  let duties: [Line]
  /// How many more, for those not among `duties`.
  let others: Line?
  let title: Line?

  /// The largest the text gets, over the sizes here.
  static let largest: CGFloat = 1.4
  /// Kept between the day and what is served.
  private static let gap: CGFloat = 4

  /// No text is smaller (docs/design-principles.md).
  private static let smallest: CGFloat = 11

  /// `size` at the phone's text size, `scale`.
  static func sized(_ size: CGFloat, _ scale: CGFloat) -> CGFloat { max(smallest, size * scale) }

  /// From `scale` down to `least` of the sizes here, a twentieth of it at a
  /// time.
  private static func scales(_ scale: CGFloat, least: CGFloat) -> [CGFloat] {
    let from = min(scale, largest)
    return (0..<20).map { from * (1 - CGFloat($0) * 0.05) }.filter { $0 == from || $0 >= least }
  }

  /// As large as the phone's text size, `scale`, has it. Too high for that:
  /// a little smaller, then the 聚會 on one line and smaller, then the same
  /// without the church's name, then without the 聚會, and last with what is
  /// served on one line.
  static func fit(
    _ day: HomeWidgetShown.Day, church: String?, width: CGFloat, height: CGFloat, scale: CGFloat,
    measure: @escaping Measure
  ) -> HomeWidgetSmall {
    func tries(_ church: String?, least: CGFloat) -> [(String?, Int, CGFloat)] {
      let all = scales(scale, least: least)
      return all.prefix(3).map { (church, 2, $0) } + all.map { (church, 1, $0) }
    }
    let tried =
      (church == nil ? [] : tries(church, least: 0.8)) + tries(nil, least: 0.6)
      + scales(scale, least: 0.5).map { (nil, 0, $0) }
    for (church, lines, by) in tried {
      let (small, high) = Laying(width: width, scale: by, measure: measure)
        .lay(day, church: church, titleLines: lines, dutyLines: 2)
      if high <= height { return small }
    }
    return Laying(width: width, scale: 0.5, measure: measure).lay(day, church: nil, titleLines: 0, dutyLines: 1).0
  }

  /// The two lines there are with no day to show, in the `height` under the
  /// icon. The second is on one line if it can be, else on two.
  static func message(
    _ text: String, note: String?, width: CGFloat, height: CGFloat, scale: CGFloat, measure: @escaping Measure
  ) -> (text: Line, note: Line?) {
    for noteLines in 1...2 {
      for by in scales(scale, least: 0.7) {
        let size = sized(15, by)
        let noteSize = sized(12, by)
        let textIs = measure(text, size, true, width)
        let noteIs = note.map { measure($0, noteSize, false, width) }
        let high = CGFloat(textIs.lines) * textIs.lineHeight + (noteIs.map { 4 + CGFloat($0.lines) * $0.lineHeight } ?? 0)
        if textIs.whole, (noteIs?.lines ?? 1) <= noteLines, high <= height {
          return (
            Line(text: text, size: size, lines: textIs.lines, bold: true),
            note.map { Line(text: $0, size: noteSize, lines: noteLines) }
          )
        }
      }
    }
    return (Line(text: text, size: smallest, lines: 3, bold: true), note.map { Line(text: $0, size: smallest, lines: 2) })
  }

  private struct Laying {
    let width: CGFloat
    let scale: CGFloat
    let measure: Measure

    private func fits(_ text: String, _ size: CGFloat, _ lines: Int, _ bold: Bool) -> Bool {
      let measured = measure(text, HomeWidgetSmall.sized(size, scale), bold, width)
      return measured.lines <= lines && measured.whole
    }

    /// The first of `sizes` it fits `lines` in whole, or the last.
    private func line(_ text: String, _ sizes: [CGFloat], lines: Int = 1, bold: Bool = false) -> Line {
      let size = sizes.first { fits(text, $0, lines, bold) } ?? sizes.last!
      return Line(text: text, size: HomeWidgetSmall.sized(size, scale), lines: lines, bold: bold)
    }

    /// One on its own: on one line if it can be.
    private func large(_ duty: String, _ sizes: [CGFloat], lines: Int) -> Line {
      if let size = sizes.first(where: { fits(duty, $0, 1, true) }) {
        return Line(text: duty, size: HomeWidgetSmall.sized(size, scale), bold: true)
      }
      return line(duty, [22, 20, 18, 16, 14], lines: lines, bold: true)
    }

    private func height(_ line: Line) -> CGFloat {
      let measured = measure(line.text, line.size, line.bold, width)
      return CGFloat(min(measured.lines, line.lines)) * measured.lineHeight
    }

    func lay(_ day: HomeWidgetShown.Day, church: String?, titleLines: Int, dutyLines: Int) -> (HomeWidgetSmall, CGFloat) {
      // An event may have no duty named: it is what is served at.
      let duties = day.duties.isEmpty ? [day.title] : day.duties
      let served: [Line]
      if duties.count == 1 {
        served = [large(duties[0], [30, 24], lines: dutyLines)]
      } else if duties.count == 2, duties.allSatisfy({ fits($0, 22, 1, true) }) {
        served = duties.map { Line(text: $0, size: HomeWidgetSmall.sized(22, scale), bold: true) }
      } else {
        served = [large(duties[0], [22], lines: dutyLines)]
      }
      let others = served.count == duties.count ? nil : line(day.others, [15], bold: true)
      let small = HomeWidgetSmall(
        church: church.map { Line(text: $0, size: HomeWidgetSmall.sized(11, scale)) },
        first: line(day.first, [17, 15, 13], bold: true),
        // A family member's name is never cut.
        second: line(day.second, [13, 12, 11], lines: day.who == nil ? 1 : 2, bold: day.who != nil),
        duties: served,
        others: others,
        title: day.duties.isEmpty || titleLines == 0 ? nil : line(day.title, [14], lines: titleLines)
      )
      let all = [small.church, small.first, small.second].compactMap { $0 } + served + [others, small.title].compactMap { $0 }
      return (small, all.map(height).reduce(HomeWidgetSmall.gap, +))
    }
  }
}
