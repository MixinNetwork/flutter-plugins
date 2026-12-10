import Flutter
import UIKit
import MobileCoreServices

@objc(PasteboardPlugin)
public class PasteboardPlugin: NSObject, FlutterPlugin {
  // Pasteboard access can block, e.g. while another app still provides the
  // data, so image and writeImage run off the main thread, in call order.
  private static let queue = DispatchQueue(label: "one.mixin.pasteboard", qos: .userInitiated)

  private static let fileURLPasteboardType = kUTTypeFileURL as String

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "pasteboard", binaryMessenger: registrar.messenger())
    let instance = PasteboardPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "image":
      image(result: result)
    case "files":
      files(result: result)
    case "writeFiles":
      if let arguments = call.arguments as? [String] {
        writeFiles(arguments, result: result)
      } else {
        result(FlutterError(code: "0", message: "arguments is not String list.", details: nil))
      }
    case "writeImage":
      if let data = call.arguments as? FlutterStandardTypedData {
        writeImageToPasteboard(data.data, result: result)
      } else {
        result(FlutterError(code: "0", message: "arguments is not data", details: nil))
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func image(result: @escaping FlutterResult) {
    Self.queue.async {
      let data = UIPasteboard.general.image?.pngData()
      DispatchQueue.main.async { result(data) }
    }
  }

  func files(result: @escaping FlutterResult, pasteboard: UIPasteboard = .general) {
    Self.queue.async {
      guard pasteboard.contains(pasteboardTypes: [Self.fileURLPasteboardType]) else {
        DispatchQueue.main.async { result(nil) }
        return
      }

      var paths: [String] = []
      if let values = pasteboard.values(
        forPasteboardType: Self.fileURLPasteboardType,
        inItemSet: nil
      ) {
        for value in values {
          if let url = self.fileURL(from: value) {
            paths.append(url.path)
          }
        }
      }

      DispatchQueue.main.async {
        result(paths.isEmpty ? nil : paths)
      }
    }
  }

  private func writeFiles(_ files: [String], result: @escaping FlutterResult) {
    Self.queue.async {
      let writeResult = self.writeFilesToPasteboard(files, pasteboard: .general)
      DispatchQueue.main.async { result(writeResult) }
    }
  }

  /// Writes file paths to the pasteboard. Returns `nil` on success, or a `FlutterError`.
  @discardableResult
  func writeFilesToPasteboard(
    _ files: [String],
    pasteboard: UIPasteboard
  ) -> Any? {
    guard !files.isEmpty else {
      return FlutterError(code: "0", message: "files is empty", details: nil)
    }

    var providers: [NSItemProvider] = []

    for path in files {
      var isDirectory: ObjCBool = false
      guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) else {
        return FlutterError(code: "0", message: "file not found: \(path)", details: nil)
      }
      if isDirectory.boolValue {
        return FlutterError(code: "0", message: "path is a directory: \(path)", details: nil)
      }

      let url = URL(fileURLWithPath: path)
      guard let provider = NSItemProvider(contentsOf: url) else {
        return FlutterError(
          code: "0",
          message: "failed to create item provider for: \(path)",
          details: nil
        )
      }
      providers.append(provider)
    }

    if #available(iOS 11.0, *) {
      pasteboard.itemProviders = providers
      return nil
    } else {
      return FlutterError(
        code: "0",
        message: "writeFiles requires iOS 11.0 or later",
        details: nil
      )
    }
  }

  private func writeImageToPasteboard(_ data: Data, result: @escaping FlutterResult) {
    Self.queue.async {
      UIPasteboard.general.image = UIImage(data: data)
      DispatchQueue.main.async { result(nil) }
    }
  }

  private func fileURL(from value: Any) -> URL? {
    if let url = value as? URL, url.isFileURL {
      return url
    }
    if let url = value as? NSURL, url.isFileURL {
      return url as URL
    }
    if let data = value as? Data,
       let url = URL(dataRepresentation: data, relativeTo: nil),
       url.isFileURL {
      return url
    }
    if let string = value as? String,
       let url = URL(string: string),
       url.isFileURL {
      return url
    }
    return nil
  }
}
