import UIKit
import UserNotifications
import ImageIO
import CryptoKit

final class PushArtwork: NSObject, URLSessionTaskDelegate {
  private static let maxBytes = 3 * 1024 * 1024
  private static let cacheBytes = 8 * 1024 * 1024
  private var redirects = 0

  /// The push's own data, wherever OneSignal put it.
  static func data(_ info: [AnyHashable: Any]) -> [String: Any] {
    let custom = info["custom"] as? [String: Any]
    if let additional = custom?["a"] as? [String: Any] { return additional }
    return Dictionary(uniqueKeysWithValues: info.compactMap { entry in
      (entry.key as? String).map { ($0, entry.value) }
    })
  }

  private static func artwork(_ data: [String: Any]) -> [String: Any]? {
    guard let pushed = data["artwork"] as? [String: Any], pushed["version"] as? Int == 1 else { return nil }
    return pushed
  }

  /// The poster of the push's kind, or nil for one the app draws nothing for.
  static func poster(_ data: [String: Any]) -> String? {
    let pushed = artwork(data)
    let key = (data["key"] as? String ?? "").split(separator: ":").first.map(String.init) ?? ""
    switch key {
    case "won", "results", "deadline", "brief", "support": return key
    case "referral", "referral-welcome": return "referral"
    case "pin-locked": return "security"
    case "poll": return pushed == nil ? "results" : "poll"
    case "activation":
      return pushed == nil && data["private"] as? Bool == true ? "paid" : "activation"
    case "payout":
      let max = data["progressMax"] as? Int ?? 0
      if max == 0 { return "returned" }
      return (data["progress"] as? Int ?? 0) < max ? "payout" : "paid"
    default:
      guard let kind = pushed?["kind"] as? String, ["poll", "brief", "activation"].contains(kind) else { return nil }
      return kind
    }
  }

  /// The business's own cover whole, else the poster [name].
  static func attachment(_ data: [String: Any], poster name: String) -> UNNotificationAttachment? {
    autoreleasepool {
      let deadline = Date().addingTimeInterval(7)
      let cover = PushArtwork().image(artwork(data)?["coverUrl"] as? String, maxSide: 1200, deadline: deadline)
      guard let picture = cover?.jpegData(compressionQuality: 0.9) ?? bundled(name) else { return nil }
      do {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("iqly-push-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(cover == nil ? "poster.png" : "cover.jpg")
        try picture.write(to: url, options: .atomic)
        NSLog("[IqlyPush] artwork poster=%@ cover=%d", name, cover != nil ? 1 : 0)
        return try UNNotificationAttachment(identifier: "iqly-artwork", url: url)
      } catch {
        NSLog("[IqlyPush] artwork attachment failed: %@", String(describing: error))
        return nil
      }
    }
  }

  private static func bundled(_ name: String) -> Data? {
    let app = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
    return try? Data(contentsOf: app.appendingPathComponent(
      "Frameworks/App.framework/flutter_assets/assets/notifications/\(name).png"))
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
