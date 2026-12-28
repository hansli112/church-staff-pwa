import CoreGraphics

/// The small widget's lines and their sizes, so that they fit: what is
/// served is the largest, the day over it, the gathering under. As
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
  let title: Line?

  /// The largest the text gets, over the sizes here.
  static let largest: CGFloat = 1.4
  /// Kept between the day and what is served.
  private static let gap: CGFloat = 4

  /// As large as the phone's text size, `scale`, has it. Too high for that:
  /// a little smaller, then the gathering on one line, then smaller still.
  static func fit(
    _ day: HomeWidgetShown.Day, church: String?, width: CGFloat, height: CGFloat, scale: CGFloat,
    measure: @escaping Measure
  ) -> HomeWidgetSmall {
    let tries: [(CGFloat, Int)] =
      [1, 0.95, 0.9].map { ($0, 2) }
      + [1, 0.95, 0.9, 0.85, 0.8, 0.75, 0.7, 0.65, 0.6, 0.55, 0.5].map { ($0, 1) }
    var last: HomeWidgetSmall?
    for (by, lines) in tries {
      let (small, high) = Laying(width: width, scale: min(scale, largest) * by, measure: measure)
        .lay(day, church: church, titleLines: lines)
      if high <= height { return small }
      last = small
    }
    return last!
  }

  private struct Laying {
    let width: CGFloat
    let scale: CGFloat
    let measure: Measure

    private func fits(_ text: String, _ size: CGFloat, _ lines: Int, _ bold: Bool) -> Bool {
      let measured = measure(text, size * scale, bold, width)
      return measured.lines <= lines && measured.whole
    }

    /// The first of `sizes` it fits `lines` in whole, or the last.
    private func line(_ text: String, _ sizes: [CGFloat], lines: Int = 1, bold: Bool = false) -> Line {
      let size = sizes.first { fits(text, $0, lines, bold) } ?? sizes.last!
      return Line(text: text, size: size * scale, lines: lines, bold: bold)
    }

    /// One on its own: on one line if it can be.
    private func large(_ duty: String, _ sizes: [CGFloat]) -> Line {
      if let size = sizes.first(where: { fits(duty, $0, 1, true) }) {
        return Line(text: duty, size: size * scale, bold: true)
      }
      return line(duty, [22, 20, 18, 16, 14], lines: 2, bold: true)
    }

    private func height(_ line: Line) -> CGFloat {
      let measured = measure(line.text, line.size, line.bold, width)
      return CGFloat(min(measured.lines, line.lines)) * measured.lineHeight
    }

    func lay(_ day: HomeWidgetShown.Day, church: String?, titleLines: Int) -> (HomeWidgetSmall, CGFloat) {
      // An event may have no duty named: it is what is served at.
      let duties = day.duties.isEmpty ? [day.title] : day.duties
      let served: [Line]
      if duties.count == 1 {
        served = [large(duties[0], [30, 24])]
      } else if duties.count == 2, duties.allSatisfy({ fits($0, 22, 1, true) }) {
        served = duties.map { Line(text: $0, size: 22 * scale, bold: true) }
      } else {
        served = [large(duties[0], [22]), line(day.others, [15], bold: true)]
      }
      let small = HomeWidgetSmall(
        church: church.map { Line(text: $0, size: 11 * scale) },
        first: line(day.first, [17, 15, 13], bold: true),
        // A family member's name is never cut.
        second: line(day.second, [13, 12, 11], lines: day.who == nil ? 1 : 2, bold: day.who != nil),
        duties: served,
        title: day.duties.isEmpty ? nil : line(day.title, [14], lines: titleLines)
      )
      let all = [small.church, small.first, small.second].compactMap { $0 } + served + [small.title].compactMap { $0 }
      return (small, all.map(height).reduce(HomeWidgetSmall.gap, +))
    }
  }
}
