import Flutter
import UIKit
import MobileCoreServices

@objc(PasteboardPlugin)
public class PasteboardPlugin: NSObject, FlutterPlugin {
  // Pasteboard access can block, e.g. while another app still provides the
  // data, so image and writeImage run off the main thread, in call order.
  private static let queue = DispatchQueue(label: "one.mixin.pasteboard", qos: .userInitiated)

  private static let imagePasteboardType = kUTTypePNG as String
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
      var paths: [String] = []

      if #available(iOS 10.0, *) {
        if let urls = pasteboard.urls {
          for url in urls where url.isFileURL {
            paths.append(url.path)
          }
        }
      }

      if paths.isEmpty {
        for item in pasteboard.items {
          if let url = self.fileURL(from: item) {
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

    var images: [UIImage] = []
    var providers: [NSItemProvider] = []
    var items: [[String: Any]] = []
    var allImages = true

    for path in files {
      var isDirectory: ObjCBool = false
      guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) else {
        return FlutterError(code: "0", message: "file not found: \(path)", details: nil)
      }
      if isDirectory.boolValue {
        return FlutterError(code: "0", message: "path is a directory: \(path)", details: nil)
      }

      let url = URL(fileURLWithPath: path)
      // Prefer contentsOf: (iOS 8+) over object: UIImage (iOS 11+) for deployment target 9.0.
      guard let provider = NSItemProvider(contentsOf: url) else {
        return FlutterError(
          code: "0",
          message: "failed to create item provider for: \(path)",
          details: nil
        )
      }
      providers.append(provider)

      if let image = UIImage(contentsOfFile: path) {
        images.append(image)
        if let pngData = image.pngData() {
          items.append([Self.imagePasteboardType: pngData])
        } else {
          items.append([Self.fileURLPasteboardType: url])
        }
      } else {
        allImages = false
        items.append([Self.fileURLPasteboardType: url])
      }
    }

    if allImages, !images.isEmpty {
      if #available(iOS 10.0, *) {
        pasteboard.images = images
      } else {
        // `images` is iOS 10+; fall back to PNG pasteboard items on iOS 9.
        pasteboard.items = images.compactMap { image in
          guard let data = image.pngData() else { return nil }
          return [Self.imagePasteboardType: data]
        }
      }
      return nil
    }

    if #available(iOS 11.0, *), providers.count == files.count {
      pasteboard.itemProviders = providers
      return nil
    }

    guard !items.isEmpty else {
      return FlutterError(code: "0", message: "no pasteboard items to write", details: nil)
    }
    if #available(iOS 10.0, *) {
      pasteboard.setItems(items)
    } else {
      pasteboard.items = items
    }
    return nil
  }

  private func writeImageToPasteboard(_ data: Data, result: @escaping FlutterResult) {
    Self.queue.async {
      UIPasteboard.general.image = UIImage(data: data)
      DispatchQueue.main.async { result(nil) }
    }
  }

  private func fileURL(from item: [String: Any]) -> URL? {
    if let url = item[Self.fileURLPasteboardType] as? URL, url.isFileURL {
      return url
    }
    if let url = item[Self.fileURLPasteboardType] as? NSURL, url.isFileURL {
      return url as URL
    }
    if let data = item[Self.fileURLPasteboardType] as? Data,
       let url = URL(dataRepresentation: data, relativeTo: nil),
       url.isFileURL {
      return url
    }
    if let string = item[Self.fileURLPasteboardType] as? String,
       let url = URL(string: string),
       url.isFileURL {
      return url
    }
    return nil
  }
}
