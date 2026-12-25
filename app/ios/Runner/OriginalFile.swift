import QuickLook
import UIKit

/// The file a roster was read from (原檔, lib/state/original_file.dart), shown
/// over the app. Its title is not the file's name, which iOS would cut short.
final class OriginalFile: NSObject, QLPreviewControllerDataSource {
  static let folder = FileManager.default.temporaryDirectory.appendingPathComponent("original_file").path

  private final class Item: NSObject, QLPreviewItem {
    let previewItemURL: URL?
    let previewItemTitle: String?

    init(path: String, title: String) {
      previewItemURL = URL(fileURLWithPath: path)
      previewItemTitle = title
    }
  }

  /// Kept here: the preview does not hold on to it.
  private var item: Item?

  /// False: iOS does not show such a file.
  func open(path: String, title: String) -> Bool {
    let item = Item(path: path, title: title)
    let window = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }.flatMap { $0.windows }.first { $0.isKeyWindow }
    guard QLPreviewController.canPreview(item), var top = window?.rootViewController else { return false }
    while let next = top.presentedViewController { top = next }
    if top is QLPreviewController { return true }
    self.item = item
    let preview = QLPreviewController()
    preview.dataSource = self
    top.present(preview, animated: true)
    return true
  }

  func numberOfPreviewItems(in controller: QLPreviewController) -> Int { item == nil ? 0 : 1 }

  func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem { item! }
}
