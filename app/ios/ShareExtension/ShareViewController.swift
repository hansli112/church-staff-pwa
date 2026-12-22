import ImageIO
import UIKit
import UniformTypeIdentifiers

/// 馬大別忙 in the share sheet: keeps the images shared (SharedImages.swift)
/// and says to open the app, which finds them there. It never opens the app
/// itself: iOS lets no share extension do that.
@objc(ShareViewController)
final class ShareViewController: UIViewController {
  private let icon = UIImageView()
  private let spinner = UIActivityIndicatorView(style: .large)
  private let heading = UILabel()
  private let detail = UILabel()
  private let done = UIButton(type: .system)

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    layOut()
    show(heading: text("keeping"), detail: [], symbol: nil)
    Task { await keep() }
  }

  /// Reads the images, no more than are taken, and keeps them.
  private func keep() async {
    let providers = (extensionContext?.inputItems ?? [])
      .compactMap { $0 as? NSExtensionItem }
      .flatMap { $0.attachments ?? [] }
      .filter { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }
    var images: [Data] = []
    var unreadable = 0
    for provider in providers {
      if images.count == SharedImages.most { break }
      if let image = await jpeg(of: provider) {
        images.append(image)
      } else {
        unreadable += 1
      }
    }
    let extra = providers.count - images.count - unreadable
    let kept = images
    let failed = unreadable
    let stored = await Task.detached {
      guard !kept.isEmpty else { return false }
      do {
        try SharedImages.put(kept, extra: extra, unreadable: failed)
        return true
      } catch {
        return false
      }
    }.value
    guard stored else {
      show(heading: text("unreadable"), detail: [], symbol: "exclamationmark.triangle")
      return
    }
    show(
      heading: images.count == 1 ? text("kept.one") : String(format: text("kept.other"), images.count),
      detail: [
        text("open"),
        extra > 0 ? String(format: text("extra"), SharedImages.most) : nil,
        unreadable == 1 ? text("left.one") : unreadable > 1 ? String(format: text("left.other"), unreadable) : nil,
      ].compactMap { $0 },
      symbol: "checkmark.circle.fill")
  }

  private func jpeg(of provider: NSItemProvider) async -> Data? {
    let type = UTType.image.identifier
    let read: Data? = await withCheckedContinuation { next in
      // The file is there only until this returns.
      provider.loadFileRepresentation(forTypeIdentifier: type) { url, _ in
        next.resume(
          returning: url
            .flatMap { CGImageSourceCreateWithURL($0 as CFURL, nil) }
            .flatMap(SharedImages.jpeg(from:)))
      }
    }
    if let read = read { return read }
    // An app that hands over the picture itself, not a file of it.
    let item = try? await provider.loadItem(forTypeIdentifier: type)
    return await Task.detached {
      let data = (item as? Data) ?? (item as? UIImage)?.jpegData(compressionQuality: 0.95)
      return data
        .flatMap { CGImageSourceCreateWithData($0 as CFData, nil) }
        .flatMap(SharedImages.jpeg(from:))
    }.value
  }

  private func show(heading: String, detail: [String], symbol: String?) {
    self.heading.text = heading
    self.detail.text = detail.joined(separator: "\n\n")
    self.detail.isHidden = detail.isEmpty
    done.isHidden = symbol == nil
    icon.isHidden = symbol == nil
    if let symbol = symbol {
      spinner.stopAnimating()
      icon.image = UIImage(systemName: symbol)
      UIAccessibility.post(notification: .screenChanged, argument: self.heading)
    } else {
      spinner.startAnimating()
    }
  }

  @objc private func close() {
    extensionContext?.completeRequest(returningItems: nil)
  }

  private func text(_ key: String) -> String { NSLocalizedString(key, comment: "") }

  private func color(light: Int, dark: Int) -> UIColor {
    UIColor {
      let rgb = $0.userInterfaceStyle == .dark ? dark : light
      return UIColor(
        red: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 0xFF) / 255, blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
    }
  }

  private func layOut() {
    // As the app's (lib/core/design/tokens.dart: accent, onAccent).
    let accent = color(light: 0x1F5FD1, dark: 0x6EA2FF)
    icon.tintColor = accent
    icon.contentMode = .scaleAspectFit
    icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 52)
    for (label, style, color) in [
      (heading, UIFont.TextStyle.title2, UIColor.label), (detail, .body, .secondaryLabel),
    ] {
      label.font = .preferredFont(forTextStyle: style)
      label.adjustsFontForContentSizeCategory = true
      label.textColor = color
      label.textAlignment = .center
      label.numberOfLines = 0
    }
    var look = UIButton.Configuration.filled()
    look.title = text("done")
    look.baseBackgroundColor = accent
    look.baseForegroundColor = color(light: 0xFFFFFF, dark: 0x00194A)
    look.cornerStyle = .large
    look.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16)
    look.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { old in
      var new = old
      new.font = .preferredFont(forTextStyle: .headline)
      return new
    }
    done.configuration = look
    done.addTarget(self, action: #selector(close), for: .touchUpInside)

    let words = UIStackView(arrangedSubviews: [spinner, icon, heading, detail])
    words.axis = .vertical
    words.spacing = 12
    // Large text: what does not fit scrolls, above the button.
    let scroll = UIScrollView()
    scroll.alwaysBounceVertical = false
    scroll.addSubview(words)
    for v in [scroll, words, done] { v.translatesAutoresizingMaskIntoConstraints = false }
    view.addSubview(scroll)
    view.addSubview(done)
    let safe = view.safeAreaLayoutGuide
    let middle = words.centerYAnchor.constraint(equalTo: scroll.frameLayoutGuide.centerYAnchor)
    middle.priority = .defaultLow
    NSLayoutConstraint.activate([
      scroll.topAnchor.constraint(equalTo: safe.topAnchor),
      scroll.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
      scroll.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
      scroll.bottomAnchor.constraint(equalTo: done.topAnchor, constant: -16),
      words.topAnchor.constraint(greaterThanOrEqualTo: scroll.contentLayoutGuide.topAnchor, constant: 24),
      words.bottomAnchor.constraint(lessThanOrEqualTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
      words.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 32),
      words.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -32),
      scroll.contentLayoutGuide.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
      scroll.contentLayoutGuide.heightAnchor.constraint(greaterThanOrEqualTo: scroll.frameLayoutGuide.heightAnchor),
      middle,
      done.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
      done.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
      done.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -16),
    ])
  }
}
