import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Images shared from another app, put here by the share extension and kept
/// until the app's import page has them (lib/state/shared_import.dart). One
/// share at a time: a new one takes the place of the last. In the App Group,
/// the one place both can reach.
///
/// Kept as a folder named by when they were shared, how many more there were
/// than are taken, and how many could not be read. Not on the main thread.
enum SharedImages {
  // As the backend takes them (functions/src/photo.ts).
  static let most = 3
  private static let bytes = 2_097_152
  /// A photo as wide as those chosen in the app (2400), held upright.
  private static let longest = 3200

  private static let making = "making"

  private static var root: URL? {
    FileManager.default
      .containerURL(forSecurityApplicationGroupIdentifier: "group.app.marthasit")?
      .appendingPathComponent("SharedImages", isDirectory: true)
  }

  /// Keeps `images`, JPEGs from `jpeg(from:)`, in place of any before.
  static func put(_ images: [Data], extra: Int, unreadable: Int) throws {
    guard var root = root else { throw CocoaError(.fileNoSuchFile) }
    let files = FileManager.default
    try files.createDirectory(at: root, withIntermediateDirectories: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try root.setResourceValues(values)
    let folder = root.appendingPathComponent(making, isDirectory: true)
    try? files.removeItem(at: folder)
    try files.createDirectory(at: folder, withIntermediateDirectories: true)
    for (i, image) in images.enumerated() {
      try image.write(to: folder.appendingPathComponent("\(i).jpg"), options: .completeFileProtection)
    }
    for old in try files.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
    where old.lastPathComponent != making {
      try? files.removeItem(at: old)
    }
    let at = Int(Date().timeIntervalSince1970 * 1000)
    try files.moveItem(at: folder, to: root.appendingPathComponent("\(at)-\(extra)-\(unreadable)", isDirectory: true))
  }

  /// Those kept: when they were shared, what was left out, and the files.
  static func waiting() -> (at: Int, extra: Int, unreadable: Int, images: [Data])? {
    guard let folder = folders().first(where: { $0.lastPathComponent != making }) else { return nil }
    let parts = folder.lastPathComponent.split(separator: "-").map { Int($0) ?? 0 } + [0, 0, 0]
    let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
    let images = files
      .sorted { $0.lastPathComponent < $1.lastPathComponent }
      .compactMap { try? Data(contentsOf: $0) }
    return (parts[0], parts[1], parts[2], images)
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

  /// The image of `source`, upright, as a JPEG the backend takes. Scaled as
  /// it is read: an extension has too little memory for a whole photo.
  static func jpeg(from source: CGImageSource) -> Data? {
    var side = longest
    for _ in 0..<4 {
      let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: side,
      ]
      guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
      for quality in [0.85, 0.7, 0.5] {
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
        guard CGImageDestinationFinalize(out) else { return nil }
        if data.length <= bytes { return data as Data }
      }
      side = side * 7 / 10
    }
    return nil
  }
}
