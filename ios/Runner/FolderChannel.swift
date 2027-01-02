import Flutter
import UIKit
import UniformTypeIdentifiers

/// Reads a folder the user picks, to upload it.
///
/// The system opens the folder to the app only while access to it is claimed.
/// It stays claimed until the app ends: the upload reads the files one by one,
/// and may be asked for again long after.
enum FolderChannel {
  static let name = "dev.termphin.termphin/folders"

  private static var picker: FolderPicker?

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: name,
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "pick" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let presenter = topController() else {
        result(FlutterError(code: "NO_PICKER", message: nil, details: nil))
        return
      }
      picker?.finish(nil)
      let current = FolderPicker { url in
        picker = nil
        guard let url else {
          result(nil)
          return
        }
        read(url, result)
      }
      picker = current
      current.show(over: presenter)
    }
  }

  private static func topController() -> UIViewController? {
    let window = UIApplication.shared.connectedScenes
      .compactMap { ($0 as? UIWindowScene)?.keyWindow }
      .first
    var top = window?.rootViewController
    while let next = top?.presentedViewController { top = next }
    return top
  }

  private static func read(_ folder: URL, _ result: @escaping FlutterResult) {
    _ = folder.startAccessingSecurityScopedResource()
    DispatchQueue.global(qos: .userInitiated).async {
      let answer = list(folder)
      DispatchQueue.main.async { result(answer) }
    }
  }

  /// Links are left out: what they lead to may be anywhere.
  private static func list(_ folder: URL) -> Any {
    let keys: [URLResourceKey] = [.isDirectoryKey, .isRegularFileKey, .fileSizeKey]
    var failure: Error?
    guard
      let found = FileManager.default.enumerator(
        at: folder,
        includingPropertiesForKeys: keys,
        options: [.producesRelativePathURLs],
        errorHandler: { _, error in
          failure = error
          return false
        }
      )
    else {
      return FlutterError(code: "READ_ERROR", message: nil, details: nil)
    }
    var entries: [[String: Any]] = []
    for case let url as URL in found {
      guard let values = try? url.resourceValues(forKeys: Set(keys)) else { continue }
      let path = url.relativePath
      if values.isDirectory == true {
        entries.append(["path": path, "folder": true])
      } else if values.isRegularFile == true {
        var entry: [String: Any] = [
          "path": path, "folder": false, "uri": url.path,
        ]
        if let size = values.fileSize { entry["size"] = size }
        entries.append(entry)
      }
    }
    if let failure {
      return FlutterError(
        code: "READ_ERROR", message: failure.localizedDescription, details: nil)
    }
    return ["name": folder.lastPathComponent, "entries": entries]
  }
}

private final class FolderPicker: NSObject, UIDocumentPickerDelegate,
  UIAdaptivePresentationControllerDelegate
{
  private var completion: ((URL?) -> Void)?

  init(_ completion: @escaping (URL?) -> Void) {
    self.completion = completion
  }

  func show(over presenter: UIViewController) {
    let controller = UIDocumentPickerViewController(forOpeningContentTypes: [.folder])
    controller.delegate = self
    presenter.present(controller, animated: true)
    controller.presentationController?.delegate = self
  }

  func finish(_ url: URL?) {
    guard let completion else { return }
    self.completion = nil
    completion(url)
  }

  func documentPicker(
    _ controller: UIDocumentPickerViewController,
    didPickDocumentsAt urls: [URL]
  ) {
    finish(urls.first)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finish(nil)
  }

  func presentationControllerDidDismiss(_ controller: UIPresentationController) {
    finish(nil)
  }
}
