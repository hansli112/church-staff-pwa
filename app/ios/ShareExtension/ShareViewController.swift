import ImageIO
import UIKit
import UniformTypeIdentifiers

/// 馬大別忙 in the share sheet: keeps what is shared (SharedImages.swift)
/// and opens the app, which finds them there. Apple documents opening it for
/// other kinds of extension only, and `extensionContext.open` does nothing
/// here; `UIApplication.open`, found up the responder chain, does, as
/// Chrome's and Firefox's do. Public API all the same. Should it not, the
/// page saying to open the app stays.
@objc(ShareViewController)
final class ShareViewController: UIViewController {
  private let icon = UIImageView()
  private let spinner = UIActivityIndicatorView(style: .large)
  private let heading = UILabel()
  /// What to do next, and under it what was left out.
  private let step = UILabel()
  private let detail = UILabel()
  private let done = UIButton(type: .system)

  /// What `lib/deep_link.dart` and the app's Info.plist know.
  private static let app = URL(string: "app.marthasit.share://import")!
  /// How long the app has to open before the page says to open it.
  private static let patience: DispatchTimeInterval = .seconds(2)

  /// The page is up, not yet or no longer otherwise.
  private var onScreen = false
  /// Set once what is shared is kept, until the app is asked to open: shows the
  /// page saying to open it, for when it does not.
  private var sayToOpen: (() -> Void)?
  private var ended = false

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    layOut()
    show(heading: text("keeping"), symbol: nil)
    Task { await keep() }
  }

  /// Not before: leaving while the sheet is still coming up can leave the app
  /// shared from stuck.
  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    onScreen = true
    openApp()
  }

  /// Swiped away while the images were still being kept: they are kept all
  /// the same, but whoever left is not taken to the app.
  override func viewDidDisappear(_ animated: Bool) {
    super.viewDidDisappear(animated)
    onScreen = false
  }

  /// A file over any images with it, as one recognition reads one or the
  /// other.
  private func keep() async {
    let shared = (extensionContext?.inputItems ?? [])
      .compactMap { $0 as? NSExtensionItem }
      .flatMap { $0.attachments ?? [] }
    for provider in shared {
      if let kind = SharedFileKind.of(provider.hasItemConformingToTypeIdentifier) {
        return await keep(provider, kind, extra: shared.filter(isFile).count - 1)
      }
    }
    await keepImages(shared.filter { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) })
  }

  /// Not the link or words an app puts beside what is shared.
  private func isFile(_ provider: NSItemProvider) -> Bool {
    let has = provider.hasItemConformingToTypeIdentifier
    if has(UTType.fileURL.identifier) || has(UTType.image.identifier) || SharedFileKind.of(has) != nil { return true }
    return has(UTType.data.identifier) && !has(UTType.url.identifier) && !has(UTType.plainText.identifier)
  }

  /// Keeps the one file taken.
  private func keep(_ provider: NSItemProvider, _ kind: SharedFileKind, extra: Int) async {
    let suggested = provider.suggestedName
    // Why not, or nil.
    let failed: String? = await withCheckedContinuation { next in
      // The file is there only until this returns.
      provider.loadFileRepresentation(forTypeIdentifier: kind.type) { url, _ in
        next.resume(returning: url.map { Self.keep($0, kind, suggested, extra: extra) } ?? "file_unreadable")
      }
    }
    if let failed = failed {
      return show(heading: text(failed), symbol: "exclamationmark.triangle")
    }
    finish(notes: extra > 0 ? [text("extra.file")] : [])
  }

  private static func keep(_ url: URL, _ kind: SharedFileKind, _ suggested: String?, extra: Int) -> String? {
    do {
      let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
      if size > kind.most { return kind == .pdf ? "pdf_too_large" : "office_too_large" }
      let file = try FileHandle(forReadingFrom: url)
      defer { try? file.close() }
      guard kind.opens(try file.read(upToCount: SharedFileKind.headBytes) ?? Data()) else { return "file_unreadable" }
      try SharedImages.put(url, name: kind.name(suggested, url.lastPathComponent), extra: extra)
      return nil
    } catch {
      return "file_unreadable"
    }
  }

  /// Reads the images, no more than are taken, and keeps them.
  private func keepImages(_ providers: [NSItemProvider]) async {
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
      show(heading: text("unreadable"), symbol: "exclamationmark.triangle")
      return
    }
    finish(
      notes: [
        extra > 0 ? String(format: text("extra"), SharedImages.most) : nil,
        unreadable == 1 ? text("left.one") : unreadable > 1 ? String(format: text("left.other"), unreadable) : nil,
      ].compactMap { $0 })
  }

  /// Opens the app; should it not open, says to, with `notes` on what was
  /// left out.
  private func finish(notes: [String]) {
    sayToOpen = { [weak self] in
      guard let self = self else { return }
      self.show(heading: self.text("kept"), next: self.text("open"), detail: notes, symbol: "checkmark.circle.fill")
    }
    openApp()
  }

  /// Once the images are kept and the page is fully up. Still waiting until
  /// the app is open, or is not going to be.
  private func openApp() {
    guard onScreen, let stay = sayToOpen else { return }
    sayToOpen = nil
    var responder: UIResponder? = self
    while let next = responder, !(next is UIApplication) { responder = next.next }
    guard let application = responder as? UIApplication else { return stay() }
    var said = false
    let say = {
      if !said { stay() }
      said = true
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.patience) { [weak self] in
      if self?.ended == false { say() }
    }
    application.open(Self.app, options: [:]) { [weak self] opened in
      // Also after the wait: the app is open, this is done with.
      if opened { self?.close() } else { say() }
    }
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

  private func show(heading: String, next: String? = nil, detail: [String] = [], symbol: String?) {
    self.heading.text = heading
    step.text = next
    step.isHidden = next == nil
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

  /// Once: 完成 and the app opening can both ask.
  @objc private func close() {
    guard !ended else { return }
    ended = true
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
      (heading, UIFont.TextStyle.title2, UIColor.label), (step, .body, .label), (detail, .subheadline, .secondaryLabel),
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

    let words = UIStackView(arrangedSubviews: [spinner, icon, heading, step, detail])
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
