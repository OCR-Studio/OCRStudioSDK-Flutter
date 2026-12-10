import Flutter
import UIKit
import CoreImage

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {

  private let imageChannel = "image_channel"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    setupImageChannel(binaryMessenger: engineBridge.applicationRegistrar.messenger())
  }

  private func setupImageChannel(binaryMessenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(
      name: imageChannel,
      binaryMessenger: binaryMessenger
    ).setMethodCallHandler { [weak self] call, result in
      guard call.method == "decodeImage" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard
        let args = call.arguments as? [String: Any],
        let jp2Data = args["jp2ImageData"] as? FlutterStandardTypedData
      else {
        result(FlutterError(code: "INVALID_ARGUMENT",
                            message: "jp2ImageData is required",
                            details: nil))
        return
      }
      self?.convertJp2ToJpeg(data: jp2Data.data, result: result)
    }
  }

  private func convertJp2ToJpeg(data: Data, result: FlutterResult) {
    guard let image = UIImage(data: data) else {
      result(FlutterError(code: "DECODE_FAILED",
                          message: "UIImage could not decode the data",
                          details: nil))
      return
    }
    guard let jpegData = image.jpegData(compressionQuality: 0.9) else {
      result(FlutterError(code: "ENCODE_FAILED",
                          message: "Could not re-encode image as JPEG",
                          details: nil))
      return
    }
    result(FlutterStandardTypedData(bytes: jpegData))
  }
}
