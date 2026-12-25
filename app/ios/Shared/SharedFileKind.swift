import Foundation

/// The files a roster is read from, as lib/domain/roster_file.dart has them.
/// The types are in the share extension's Info.plist too.
enum SharedFileKind: String, CaseIterable {
  case pdf, docx, doc, xlsx, xls

  // As the backend takes them (functions/src/photo.ts).
  private static let pdfBytes = 20_971_520
  private static let officeBytes = 10_485_760
  /// As much of a file as `opens` needs.
  static let headBytes = 1024

  var type: String {
    switch self {
    case .pdf: return "com.adobe.pdf"
    case .docx: return "org.openxmlformats.wordprocessingml.document"
    case .doc: return "com.microsoft.word.doc"
    case .xlsx: return "org.openxmlformats.spreadsheetml.sheet"
    case .xls: return "com.microsoft.excel.xls"
    }
  }

  /// The most such a file can be, in bytes.
  var most: Int { self == .pdf ? Self.pdfBytes : Self.officeBytes }

  /// The kind whose type something `conforms` to.
  static func of(_ conforms: (String) -> Bool) -> SharedFileKind? {
    allCases.first { conforms($0.type) }
  }

  /// Whether a file that begins with `head` can be one.
  func opens(_ head: Data) -> Bool {
    let zip = head.starts(with: [0x50, 0x4B, 3, 4])
    let ole = head.starts(with: [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1])
    switch self {
    case .pdf: return head.prefix(Self.headBytes).range(of: Data("%PDF-".utf8)) != nil
    case .doc, .xls: return ole
    // An older file around it: one with a password.
    case .docx, .xlsx: return zip || ole
    }
  }

  /// What to call it: as the other app `suggested`, or as its `file` is
  /// called, ending as the app knows this kind by.
  func name(_ suggested: String?, _ file: String?) -> String {
    let names = [suggested, file].compactMap { $0 }.filter { !$0.isEmpty }
    let whole = names.first { ($0 as NSString).pathExtension.lowercased() == rawValue }
    return whole ?? "\(names.first ?? "file").\(rawValue)"
  }
}
