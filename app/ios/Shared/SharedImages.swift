import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Images, or one PDF, Word or Excel file, shared from another app, put here by the share extension and kept
/// until the app's import page has them (lib/state/shared_import.dart). One
/// share at a time: a new one takes the place of the last. In the App Group,
/// the one place both can reach.
///
/// Kept as a folder named by when they were shared, how many more there were
/// than are taken, and how many could not be read. A file is in it as `file`,
/// its name in `name`. Not on the main thread.
enum SharedImages {
  // As the backend takes them (functions/src/photo.ts).
  static let most = 3
  private static let bytes = 2_097_152
  /// As wide as photos chosen in the app are.
  private static let widest = 2400.0
  /// And never too much to hold (4 bytes each): a share extension is killed
  /// at about 120 MB. A long screenshot (1170 × 8000) fits whole.
  private static let pixels = 10_000_000.0
  /// The most read whole, to be drawn smaller: a 12-megapixel photo.
  private static let whole = 16_000_000.0
  /// A HEIC, what an iPhone's camera makes, made smaller or turned: reading
  /// it holds about 12 MB for each million of these. About 2030 × 2700.
  private static let heicPixels = 5_500_000.0
  /// The most read whole of one with more than 8 bits a colour (HDR), whose
  /// thumbnail takes more than twice that.
  private static let deepPixels = 8_000_000.0

  private static let making = "making"
  private static let fileName = "file"
  private static let nameName = "name"
  /// Being made for longer than this, the extension was killed half way.
  private static let abandoned: TimeInterval = 5 * 60

  private static var root: URL? {
    FileManager.default
      .containerURL(forSecurityApplicationGroupIdentifier: "group.app.marthasit")?
      .appendingPathComponent("SharedImages", isDirectory: true)
  }

  /// Keeps `images`, JPEGs from `jpeg(from:)`, in place of any before.
  static func put(_ images: [Data], extra: Int, unreadable: Int) throws {
    try put(extra: extra, unreadable: unreadable) { folder in
      for (i, image) in images.enumerated() {
        try image.write(to: folder.appendingPathComponent("\(i).jpg"), options: .completeFileProtection)
      }
    }
  }

  /// Keeps a copy of `file`, never read whole, in place of any before.
  static func put(_ file: URL, name: String, extra: Int) throws {
    try put(extra: extra, unreadable: 0) { folder in
      let copy = folder.appendingPathComponent(fileName)
      try FileManager.default.copyItem(at: file, to: copy)
      try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: copy.path)
      try Data(name.utf8).write(to: folder.appendingPathComponent(nameName), options: .completeFileProtection)
    }
  }

  private static func put(extra: Int, unreadable: Int, fill: (URL) throws -> Void) throws {
    guard var root = root else { throw CocoaError(.fileNoSuchFile) }
    let files = FileManager.default
    try files.createDirectory(at: root, withIntermediateDirectories: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try root.setResourceValues(values)
    let folder = root.appendingPathComponent(making, isDirectory: true)
    try? files.removeItem(at: folder)
    // Nothing half made is left behind; moved into place, it is not there.
    defer { try? files.removeItem(at: folder) }
    try files.createDirectory(at: folder, withIntermediateDirectories: true)
    try fill(folder)
    for old in try files.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
    where old.lastPathComponent != making {
      try? files.removeItem(at: old)
    }
    let at = Int(Date().timeIntervalSince1970 * 1000)
    try files.moveItem(at: folder, to: root.appendingPathComponent("\(at)-\(extra)-\(unreadable)", isDirectory: true))
  }

  /// Those kept: when they were shared, what was left out, and the files.
  /// Deletes what an extension killed half way left. One still being made is
  /// another process's, and stays.
  static func waiting() -> (at: Int, extra: Int, unreadable: Int, images: [Data], file: (path: String, name: String)?)? {
    for folder in folders() where folder.lastPathComponent == making {
      let changed = (try? folder.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
      if let changed = changed, abs(changed.timeIntervalSinceNow) > abandoned {
        try? FileManager.default.removeItem(at: folder)
      }
    }
    guard let folder = folders().first(where: { $0.lastPathComponent != making }) else { return nil }
    let parts = folder.lastPathComponent.split(separator: "-").map { Int($0) ?? 0 } + [0, 0, 0]
    if let name = try? String(contentsOf: folder.appendingPathComponent(nameName), encoding: .utf8) {
      return (parts[0], parts[1], parts[2], [], (folder.appendingPathComponent(fileName).path, name))
    }
    let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
    let images = files
      .sorted { $0.lastPathComponent < $1.lastPathComponent }
      .compactMap { try? Data(contentsOf: $0) }
    return (parts[0], parts[1], parts[2], images, nil)
  }

  /// Deletes those shared at `at`, or any.
  static func clear(_ at: Int?) {
    for folder in folders() where at == nil || folder.lastPathComponent.hasPrefix("\(at!)-") {
      try? FileManager.default.removeItem(at: folder)
    }
  }

  private static func folders() -> [URL] {
    guard let root = root else { return [] }
    return (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
  }

  /// The image of `source`, upright, as a JPEG the backend takes. By its
  /// width, not its longer side: a long screenshot is mostly height, and its
  /// words must stay readable.
  static func jpeg(from source: CGImageSource) -> Data? {
    guard
      let about = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
      let width = (about[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue,
      let height = (about[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue,
      width > 0, height > 0
    else { return nil }
    let turned = (about[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
    // From 5 on it is kept lying on its side.
    let upright = turned >= 5 ? CGSize(width: height, height: width) : CGSize(width: width, height: height)
    var scale = min(1, widest / upright.width, (pixels / (width * height)).squareRoot())
    // Used as it is, a HEIC too is read bit by bit.
    let bits = readInBits(source) || (scale == 1 && turned == 1)
    // Every how many pixels one is read; 0 where that is not set here.
    var step = 0.0
    if !bits {
      scale = min(scale, (heicPixels / (width * height)).squareRoot())
      if let depth = about[kCGImagePropertyDepth] as? NSNumber, depth.intValue > 8 {
        step = 1
        while width * height / (step * step) > deepPixels { step *= 2 }
        scale = min(scale, 1 / step)
      }
    }
    for _ in 0..<4 {
      // Each round's picture is let go before the next is made.
      let round: (failed: Bool, data: Data?) = autoreleasepool {
        guard let image = picture(source, upright, turned: turned, scale: scale, bits: bits, step: step)
        else { return (true, nil) }
        for quality in [0.85, 0.7, 0.5] {
          guard let data = autoreleasepool(invoking: { encoded(image, quality: quality) }) else { return (true, nil) }
          if data.count <= bytes { return (false, data) }
        }
        return (false, nil)
      }
      if round.failed { return nil }
      if let data = round.data { return data }
      scale *= 0.7
    }
    return nil
  }

  /// Whether ImageIO reads `source` bit by bit when it is drawn smaller. Any
  /// other kind, HEIC above all, it holds whole, beside what is drawn.
  private static func readInBits(_ source: CGImageSource) -> Bool {
    let type = CGImageSourceGetType(source) as String?
    return type == UTType.jpeg.identifier || type == UTType.png.identifier
  }

  /// `source` at `scale` of its `upright` size, holding as little as it can:
  /// drawn smaller from a picture read bit by bit (`bits`), or else as the
  /// thumbnail ImageIO makes, unless `step` is set. Turned upright after, by
  /// itself: ImageIO doing both at once holds one copy more.
  private static func picture(
    _ source: CGImageSource, _ upright: CGSize, turned: Int, scale: Double, bits: Bool, step: Double
  ) -> CGImage? {
    // How far round it is to be turned; nil for the mirrored ones, which no
    // camera or screenshot makes, left to ImageIO.
    let angle: Double? = [1: 0, 3: Double.pi, 6: -Double.pi / 2, 8: Double.pi / 2][turned]
    // A photo of 48 megapixels is read at half its size to begin with.
    let half = step > 0 ? step : scale <= 0.5 ? 2.0 : 1
    let large = upright.width * upright.height / (half * half) > whole
    var image: CGImage?
    if let angle = angle, step > 0 || (bits && !large) {
      var options: [CFString: Any] = [kCGImageSourceShouldCache: false]
      if half > 1 { options[kCGImageSourceSubsampleFactor] = Int(half) }
      image = CGImageSourceCreateImageAtIndex(source, 0, options as CFDictionary)
      if scale < 1 {
        let lying = turned >= 5 ? CGSize(width: upright.height, height: upright.width) : upright
        image = image.flatMap { drawn($0, width: lying.width * scale, height: lying.height * scale) }
      }
      if angle == 0 { return image }
    } else {
      let side = max(upright.width, upright.height) * (bits && large ? min(scale, 0.49) : scale)
      let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: angle == nil,
        kCGImageSourceThumbnailMaxPixelSize: max(1, Int(side)),
        kCGImageSourceShouldCache: false,
      ]
      image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
    guard let angle = angle, angle != 0 else { return image }
    return image.flatMap { drawn($0, width: Double($0.width), height: Double($0.height), turnedBy: angle) }
  }

  /// `image` drawn `width` by `height` on white, then turned.
  private static func drawn(_ image: CGImage, width: Double, height: Double, turnedBy angle: Double = 0) -> CGImage? {
    let size = CGSize(width: max(1, width.rounded()), height: max(1, height.rounded()))
    let sideways = abs(angle) == Double.pi / 2
    let page = sideways ? CGSize(width: size.height, height: size.width) : size
    guard
      let space = CGColorSpace(name: CGColorSpace.sRGB),
      let context = CGContext(
        data: nil, width: Int(page.width), height: Int(page.height), bitsPerComponent: 8, bytesPerRow: 0,
        space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { return nil }
    // Only under what can be see-through: drawn over something, a picture
    // is held once more.
    if ![.none, .noneSkipFirst, .noneSkipLast].contains(image.alphaInfo) {
      context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
      context.fill(CGRect(origin: .zero, size: page))
    }
    context.interpolationQuality = .high
    context.translateBy(x: page.width / 2, y: page.height / 2)
    context.rotate(by: angle)
    context.draw(image, in: CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height))
    return context.makeImage()
  }

  private static func encoded(_ image: CGImage, quality: Double) -> Data? {
    let data = NSMutableData()
    guard
      let out = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)
    else { return nil }
    // What is see-through turns white, not black.
    let how: [CFString: Any] = [
      kCGImageDestinationLossyCompressionQuality: quality,
      kCGImageDestinationBackgroundColor: CGColor(red: 1, green: 1, blue: 1, alpha: 1),
    ]
    CGImageDestinationAddImage(out, image, how as CFDictionary)
    return CGImageDestinationFinalize(out) ? data as Data : nil
  }
}
