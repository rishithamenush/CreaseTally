import Foundation
import Vision

#if canImport(Flutter)
import Flutter
#elseif canImport(FlutterMacOS)
import FlutterMacOS
#endif

@available(iOS 15.0, macOS 12.0, *)
func playerPortraitMask(_ image: Data) throws -> (Data, Int, Int) {
    let request = VNGeneratePersonSegmentationRequest()
    request.qualityLevel = .accurate
    request.outputPixelFormat = kCVPixelFormatType_OneComponent8
    do {
        try VNImageRequestHandler(data: image, options: [:]).perform([request])
    } catch {
        // Some devices cannot schedule the accurate model on their neural engine.
        request.qualityLevel = .balanced
        try VNImageRequestHandler(data: image, options: [:]).perform([request])
    }
    guard let buffer = request.results?.first?.pixelBuffer,
          CVPixelBufferLockBaseAddress(buffer, .readOnly) == kCVReturnSuccess else {
        throw CocoaError(.fileReadCorruptFile)
    }
    defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
    guard let address = CVPixelBufferGetBaseAddress(buffer) else {
        throw CocoaError(.fileReadCorruptFile)
    }
    let width = CVPixelBufferGetWidth(buffer)
    let height = CVPixelBufferGetHeight(buffer)
    let stride = CVPixelBufferGetBytesPerRow(buffer)
    let bytes = address.assumingMemoryBound(to: UInt8.self)
    var alpha = Data(capacity: width * height)
    for y in 0..<height {
        alpha.append(bytes.advanced(by: stride * y), count: width)
    }
    return (alpha, width, height)
}

#if canImport(Flutter) || canImport(FlutterMacOS)
func registerPlayerPortraits(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "creasetally/portrait", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, reply in
        guard call.method == "personMask" else {
            reply(FlutterMethodNotImplemented)
            return
        }
        guard #available(iOS 15.0, macOS 12.0, *) else {
            reply(FlutterMethodNotImplemented)
            return
        }
        guard let image = call.arguments as? FlutterStandardTypedData else {
            reply(FlutterError(code: "input", message: "Missing portrait", details: nil))
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let (alpha, width, height) = try playerPortraitMask(image.data)
                DispatchQueue.main.async {
                    reply(["alpha": FlutterStandardTypedData(bytes: alpha), "width": width, "height": height])
                }
            } catch {
                DispatchQueue.main.async {
                    reply(FlutterError(code: "segmentation", message: error.localizedDescription, details: nil))
                }
            }
        }
    }
}
#endif
