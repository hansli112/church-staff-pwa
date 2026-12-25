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
