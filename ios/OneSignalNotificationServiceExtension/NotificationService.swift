import UserNotifications
import OneSignalExtension

class NotificationService: UNNotificationServiceExtension {
  var contentHandler: ((UNNotificationContent) -> Void)?
  var receivedRequest: UNNotificationRequest!
  var bestAttemptContent: UNMutableNotificationContent?
  private let completionLock = NSLock()
  private var completed = false

  override func didReceive(
    _ request: UNNotificationRequest,
    withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
  ) {
    self.receivedRequest = request
    self.contentHandler = contentHandler
    self.bestAttemptContent = request.content.mutableCopy() as? UNMutableNotificationContent

    if let bestAttemptContent = bestAttemptContent {
      OneSignalExtension.didReceiveNotificationExtensionRequest(
        self.receivedRequest,
        with: bestAttemptContent,
        withContentHandler: { [weak self] content in
          guard let self = self else { return }
          let data = PushArtwork.data(request.content.userInfo)
          guard let poster = PushArtwork.poster(data) else {
            self.finish(content)
            return
          }
          DispatchQueue.global(qos: .userInitiated).async {
            let updated = content.mutableCopy() as? UNMutableNotificationContent
            if let updated = updated, let attachment = PushArtwork.attachment(data, poster: poster) {
              updated.attachments = [attachment]
              self.completionLock.lock()
              self.bestAttemptContent = updated
              self.completionLock.unlock()
              self.finish(updated)
            } else {
              NSLog("[IqlyPush] native artwork unavailable; displaying original")
              self.finish(content)
            }
          }
        }
      )
    } else {
      finish(request.content)
    }
  }

  private func finish(_ content: UNNotificationContent) {
    completionLock.lock()
    if completed {
      completionLock.unlock()
      return
    }
    completed = true
    let handler = contentHandler
    contentHandler = nil
    completionLock.unlock()
    NSLog("[IqlyPush] notification completed attachments=%d", content.attachments.count)
    handler?(content)
  }

  override func serviceExtensionTimeWillExpire() {
    completionLock.lock()
    let content = bestAttemptContent
    completionLock.unlock()
    if let content = content {
      OneSignalExtension.serviceExtensionTimeWillExpireRequest(
        self.receivedRequest,
        with: content
      )
      finish(content)
    }
  }
}
