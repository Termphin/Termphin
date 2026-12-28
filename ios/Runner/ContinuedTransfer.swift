import BackgroundTasks
import UIKit

/// Keeps transfers running after the app is left, as one continued task
/// (`BGContinuedProcessingTask`, iOS 26+).
///
/// The system takes such a task only while the app is on screen, straight
/// after the user asked for the work. So all transfers share one: a file that
/// was waiting in the queue starts later, maybe with the app already gone, and
/// joins the task that is still running. The task ends a moment after the last
/// transfer, long enough for the queue to hand over.
///
/// The system shows the progress and a button to stop, and calls the same
/// expiration handler for that button as for a task it ends itself. It can
/// refuse a task too; the transfer then goes back to `TransferActivityChannel`
/// and the ordinary grant of `BackgroundTaskChannel`.
///
/// Everything here runs on the main thread.
@available(iOS 26.0, *)
final class ContinuedTransfer {
  static let shared = ContinuedTransfer()

  private static let unitsPerTransfer: Int64 = 1_000_000
  private static let launchTimeout: TimeInterval = 5
  private static let handOver: TimeInterval = 1.5
  private static let stopTimeout: TimeInterval = 2

  /// Gets the last `showProgress` arguments of a transfer the task no longer
  /// covers, or never did, while the transfer itself goes on.
  var onReleased: (([String: Any]) -> Void)?

  /// Gets the transfers that have to stop.
  var onStopped: (([Int]) -> Void)?

  private struct Transfer {
    let id: Int
    var args: [String: Any]
    var units: Int64 = 0
  }

  private var transfers: [Transfer] = []
  private var released: Set<Int> = []
  private var finishedCount: Int64 = 0
  private var anyFailed = false
  private var stopping = false
  private var identifier: String?
  private var task: BGContinuedProcessingTask?
  private var ending: DispatchWorkItem?

  /// Whether the call was about a transfer the task covers. One that was not
  /// is left to the caller.
  func handle(_ method: String, _ args: [String: Any]) -> Bool {
    guard let id = args["id"] as? Int else { return false }
    switch method {
    case "showProgress":
      return show(id, args)
    case "advance":
      return advance(id, to: args["fraction"] as? Double)
    case "showComplete":
      return finish(id, failed: false)
    case "cancelNotification":
      return finish(id, failed: args["failed"] as? Bool ?? false)
    default:
      return false
    }
  }

  private func show(_ id: Int, _ args: [String: Any]) -> Bool {
    if released.contains(id) { return false }
    if let index = transfers.firstIndex(where: { $0.id == id }) {
      transfers[index].args = args
      refresh()
      return true
    }
    if stopping {
      released.insert(id)
      return false
    }
    if identifier == nil {
      guard UIApplication.shared.applicationState != .background,
        request(for: args)
      else {
        released.insert(id)
        return false
      }
    }
    ending?.cancel()
    ending = nil
    transfers.append(Transfer(id: id, args: args))
    refresh()
    return true
  }

  /// Every call is a sign of life, so it moves the task on by at least one
  /// unit: a folder being listed has no fraction, and one of a huge file may
  /// not change between two calls.
  private func advance(_ id: Int, to fraction: Double?) -> Bool {
    guard let index = transfers.firstIndex(where: { $0.id == id }) else {
      return false
    }
    let full = Self.unitsPerTransfer
    let reached = Int64(min(max(fraction ?? 0, 0), 1) * Double(full))
    transfers[index].units = min(max(transfers[index].units + 1, reached), full - 1)
    refresh()
    return true
  }

  private func finish(_ id: Int, failed: Bool) -> Bool {
    if released.remove(id) != nil { return false }
    guard let index = transfers.firstIndex(where: { $0.id == id }) else {
      return false
    }
    transfers.remove(at: index)
    finishedCount += 1
    if failed { anyFailed = true }
    refresh()
    if transfers.isEmpty && task != nil {
      if stopping { end(success: false) } else { endSoon() }
    }
    return true
  }

  private func request(for args: [String: Any]) -> Bool {
    guard let bundle = Bundle.main.bundleIdentifier else { return false }
    let identifier = "\(bundle).transfer.\(UUID().uuidString)"
    let registered = BGTaskScheduler.shared.register(
      forTaskWithIdentifier: identifier,
      using: .main
    ) { [weak self] task in
      guard let self, let task = task as? BGContinuedProcessingTask else {
        task.setTaskCompleted(success: false)
        return
      }
      self.launched(task, as: identifier)
    }
    guard registered else { return false }

    let request = BGContinuedProcessingTaskRequest(
      identifier: identifier,
      title: args["fileName"] as? String ?? "",
      subtitle: args["subtitle"] as? String ?? ""
    )
    request.strategy = .fail
    self.identifier = identifier
    DispatchQueue.global(qos: .userInitiated).async {
      do {
        try BGTaskScheduler.shared.submit(request)
        DispatchQueue.main.async {
          guard self.identifier != identifier else { return }
          BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: identifier)
        }
      } catch {
        NSLog("Continued transfer refused: \(error)")
        DispatchQueue.main.async { self.release(identifier) }
      }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.launchTimeout) {
      guard self.identifier == identifier, self.task == nil else { return }
      BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: identifier)
      self.release(identifier)
    }
    return true
  }

  private func launched(_ task: BGContinuedProcessingTask, as identifier: String) {
    guard self.identifier == identifier else {
      task.setTaskCompleted(success: false)
      return
    }
    self.task = task
    task.expirationHandler = { [weak self] in
      DispatchQueue.main.async { self?.expired(identifier) }
    }
    refresh()
    if transfers.isEmpty { endSoon() }
  }

  /// On screen the app needs no task, so the transfers go on without it.
  /// Anywhere else they stop: the user pressed the button, or the system is
  /// about to freeze the app. The task is held until they have, so there is
  /// time to clear the half-written file off the server.
  private func expired(_ identifier: String) {
    guard self.identifier == identifier else { return }
    if UIApplication.shared.applicationState == .active {
      release(identifier)
      return
    }
    if transfers.isEmpty {
      end(success: !anyFailed)
      return
    }
    stopping = true
    onStopped?(transfers.map(\.id))
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.stopTimeout) {
      guard self.identifier == identifier else { return }
      self.released.formUnion(self.transfers.map(\.id))
      self.end(success: false)
    }
  }

  private func release(_ identifier: String) {
    guard self.identifier == identifier else { return }
    let left = transfers
    released.formUnion(left.map(\.id))
    end(success: false)
    for transfer in left { onReleased?(transfer.args) }
  }

  private func endSoon() {
    let work = DispatchWorkItem { [weak self] in
      guard let self else { return }
      self.end(success: !self.anyFailed)
    }
    ending = work
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.handOver, execute: work)
  }

  private func end(success: Bool) {
    ending?.cancel()
    ending = nil
    if let task {
      if success { task.progress.completedUnitCount = task.progress.totalUnitCount }
      task.setTaskCompleted(success: success)
    }
    task = nil
    identifier = nil
    transfers = []
    finishedCount = 0
    anyFailed = false
    stopping = false
  }

  /// The bar covers every transfer since the task began. It stays one unit
  /// short until the task ends, since another transfer may still join.
  private func refresh() {
    guard let task else { return }
    let full = Self.unitsPerTransfer
    let total = (finishedCount + Int64(transfers.count)) * full
    let done = finishedCount * full + transfers.reduce(0) { $0 + $1.units }
    task.progress.totalUnitCount = max(total, 1)
    task.progress.completedUnitCount = min(done, max(total, 1) - 1)
    guard let args = transfers.first?.args else { return }
    let title = args["fileName"] as? String ?? task.title
    let subtitle = args["subtitle"] as? String ?? task.subtitle
    if title != task.title || subtitle != task.subtitle {
      task.updateTitle(title, subtitle: subtitle)
    }
  }
}
