import UIKit
import UserNotifications
import ImageIO
import CryptoKit
import CoreText

final class PushArtwork: NSObject, URLSessionTaskDelegate {
  private static let maxBytes = 3 * 1024 * 1024
  private static let cacheBytes = 8 * 1024 * 1024
  private static let brand = UIColor(red: 45 / 255, green: 0, blue: 72 / 255, alpha: 1)
  private static let cream = UIColor(red: 254 / 255, green: 251 / 255, blue: 247 / 255, alpha: 1)
  private static let accent = UIColor(red: 245 / 255, green: 128 / 255, blue: 40 / 255, alpha: 1)
  private var redirects = 0

  static func metadata(_ info: [AnyHashable: Any]) -> [String: Any]? {
    let custom = info["custom"] as? [String: Any]
    let additional = custom?["a"] as? [String: Any]
    let data = additional?["artwork"] as? [String: Any] ?? info["artwork"] as? [String: Any]
    guard let data = data, data["version"] as? Int == 1,
          let kind = data["kind"] as? String, ["poll", "brief", "activation"].contains(kind),
          let title = data["title"] as? String, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else { return nil }
    return data
  }

  static func attachment(_ data: [String: Any]) -> UNNotificationAttachment? {
    autoreleasepool {
      let deadline = Date().addingTimeInterval(7)
      let loader = PushArtwork()
      let logo = loader.image(data["logoUrl"] as? String, maxSide: 256, deadline: deadline)
      let cover = loader.image(data["coverUrl"] as? String, maxSide: 1024, deadline: deadline)
      let format = UIGraphicsImageRendererFormat()
      format.scale = 1
      format.opaque = true
      let image = UIGraphicsImageRenderer(size: CGSize(width: 1200, height: 600), format: format).image { renderer in
        let context = renderer.cgContext
        brand.setFill()
        context.fill(CGRect(x: 0, y: 0, width: 1200, height: 600))
        if let cover = cover {
          draw(cover, in: CGRect(x: 730, y: 0, width: 470, height: 600), fill: true, context: context)
          let colors = [brand.cgColor, brand.withAlphaComponent(0.5).cgColor] as CFArray
          if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
            context.saveGState()
            context.clip(to: CGRect(x: 620, y: 0, width: 580, height: 600))
            context.drawLinearGradient(gradient, start: CGPoint(x: 620, y: 0), end: CGPoint(x: 1040, y: 0), options: [.drawsAfterEndLocation])
            context.restoreGState()
          }
        }
        cream.setFill()
        context.fillEllipse(in: CGRect(x: 56, y: 42, width: 76, height: 76))
        if let logo = logo {
          context.saveGState()
          context.addEllipse(in: CGRect(x: 60, y: 46, width: 68, height: 68))
          context.clip()
          draw(logo, in: CGRect(x: 60, y: 46, width: 68, height: 68), fill: false, context: context)
          context.restoreGState()
        }
        let bold = font("PlusJakartaSans-Bold", size: 50, weight: .bold)
        let regular = font("PlusJakartaSans-Regular", size: 28, weight: .regular)
        text(String((data["eyebrow"] as? String ?? "The business").prefix(100)),
          in: CGRect(x: 152, y: 40, width: 980, height: 40), font: bold.withSize(30), color: cream)
        let kind = data["kind"] as? String ?? "brief"
        let label = kind == "poll" ? "QUICK POLL" : kind == "brief" ? "CHALLENGE" : "ACTIVATION"
        text(label, in: CGRect(x: 152, y: 87, width: 980, height: 30), font: bold.withSize(22), color: accent)
        let width: CGFloat = cover == nil ? 1088 : 670
        let title = String((data["title"] as? String ?? "").prefix(180))
        let titleHeight = min(180, (title as NSString).boundingRect(
          with: CGSize(width: width, height: 180), options: [.usesLineFragmentOrigin, .usesFontLeading],
          attributes: [.font: bold], context: nil).height + 5)
        text(title, in: CGRect(x: 56, y: 160, width: width, height: titleHeight), font: bold, color: cream)
        let captionY = 180 + titleHeight
        text(String((data["caption"] as? String ?? "").prefix(500)),
          in: CGRect(x: 56, y: captionY, width: width, height: max(35, 500 - captionY)), font: regular, color: cream)
        accent.setFill()
        UIBezierPath(roundedRect: CGRect(x: 56, y: 540, width: 12, height: 34), cornerRadius: 6).fill()
        text("iQLY · iqly.net", in: CGRect(x: 88, y: 540, width: 500, height: 40), font: bold.withSize(24), color: cream)
      }
      do {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("iqly-push-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("poster.png")
        guard let png = image.pngData() else { return nil }
        try png.write(to: url, options: .atomic)
        let attachment = try UNNotificationAttachment(identifier: "iqly-artwork", url: url)
        NSLog("[IqlyPush] artwork rendered kind=%@ logo=%d cover=%d", data["kind"] as? String ?? "", logo != nil ? 1 : 0, cover != nil ? 1 : 0)
        return attachment
      } catch {
        NSLog("[IqlyPush] artwork attachment failed: %@", String(describing: error))
        return nil
      }
    }
  }

  private static func draw(_ image: UIImage, in box: CGRect, fill: Bool, context: CGContext) {
    let scale = fill ? max(box.width / image.size.width, box.height / image.size.height)
      : min(box.width / image.size.width, box.height / image.size.height)
    let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
    context.saveGState()
    context.clip(to: box)
    image.draw(in: CGRect(x: box.midX - size.width / 2, y: box.midY - size.height / 2, width: size.width, height: size.height))
    context.restoreGState()
  }

  private static func text(_ value: String, in box: CGRect, font: UIFont, color: UIColor) {
    let paragraph = NSMutableParagraphStyle()
    paragraph.lineBreakMode = .byTruncatingTail
    paragraph.lineSpacing = 5
    UIGraphicsGetCurrentContext()?.saveGState()
    UIGraphicsGetCurrentContext()?.clip(to: box)
    (value as NSString).draw(in: box, withAttributes: [.font: font, .foregroundColor: color, .paragraphStyle: paragraph])
    UIGraphicsGetCurrentContext()?.restoreGState()
  }

  private static func font(_ name: String, size: CGFloat, weight: UIFont.Weight) -> UIFont {
    let app = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
    let url = app.appendingPathComponent("Frameworks/App.framework/flutter_assets/assets/fonts/\(name).ttf")
    if let provider = CGDataProvider(url: url as CFURL), let graphicsFont = CGFont(provider),
       let postscript = graphicsFont.postScriptName {
      CTFontManagerRegisterGraphicsFont(graphicsFont, nil)
      if let font = UIFont(name: postscript as String, size: size) { return font }
    }
    return UIFont.systemFont(ofSize: size, weight: weight)
  }

  private static func allowed(_ url: URL) -> Bool {
    guard url.scheme == "https", url.port == nil || url.port == 443, let host = url.host else { return false }
    return host == "iqly.net" || host.hasSuffix(".iqly.net")
  }

  private func image(_ address: String?, maxSide: Int, deadline: Date) -> UIImage? {
    guard let address = address, address.count <= 1024, let url = URL(string: address), Self.allowed(url) else { return nil }
    let manager = FileManager.default
    let directory = manager.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("iqly-push-artwork", isDirectory: true)
    try? manager.createDirectory(at: directory, withIntermediateDirectories: true)
    let hash = SHA256.hash(data: Data(address.utf8)).map { String(format: "%02x", $0) }.joined()
    let file = directory.appendingPathComponent(hash)
    let modified = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    var bytes: Data?
    if let modified = modified, Date().timeIntervalSince(modified) < 21600,
       let attributes = try? manager.attributesOfItem(atPath: file.path),
       let count = attributes[.size] as? NSNumber, count.intValue <= Self.maxBytes {
      bytes = try? Data(contentsOf: file, options: .mappedIfSafe)
    }
    if bytes == nil {
      bytes = download(url, deadline: deadline)
      if let bytes = bytes {
        try? bytes.write(to: file, options: .atomic)
        trim(directory)
      }
    }
    guard let bytes = bytes, bytes.count <= Self.maxBytes,
          let source = CGImageSourceCreateWithData(bytes as CFData, nil),
          let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSide,
          ] as CFDictionary) else { return nil }
    return UIImage(cgImage: image)
  }

  private func download(_ url: URL, deadline: Date) -> Data? {
    let remaining = deadline.timeIntervalSinceNow
    if remaining <= 0 { return nil }
    let config = URLSessionConfiguration.ephemeral
    config.timeoutIntervalForRequest = min(2.5, remaining)
    config.timeoutIntervalForResource = min(3, remaining)
    redirects = 0
    let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
    let semaphore = DispatchSemaphore(value: 0)
    var result: Data?
    let task = session.downloadTask(with: url) { file, response, error in
      defer { semaphore.signal() }
      guard error == nil, let file = file, let response = response as? HTTPURLResponse,
            response.statusCode == 200, response.mimeType?.hasPrefix("image/") == true,
            let attributes = try? FileManager.default.attributesOfItem(atPath: file.path),
            let size = attributes[.size] as? NSNumber, size.intValue <= Self.maxBytes else { return }
      result = try? Data(contentsOf: file, options: .mappedIfSafe)
    }
    task.resume()
    let complete = semaphore.wait(timeout: .now() + min(3, remaining)) == .success
    if !complete { task.cancel() }
    session.invalidateAndCancel()
    return complete ? result : nil
  }

  func urlSession(_ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void) {
    redirects += 1
    completionHandler(redirects <= 3 && request.url.map(Self.allowed) == true ? request : nil)
  }

  private func trim(_ directory: URL) {
    let manager = FileManager.default
    let files = (try? manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey])) ?? []
    let sorted = files.sorted {
      let a = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
      let b = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
      return a > b
    }
    var bytes = 0
    for (index, file) in sorted.enumerated() {
      bytes += (try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
      if index >= 24 || bytes > Self.cacheBytes { try? manager.removeItem(at: file) }
    }
  }
}
