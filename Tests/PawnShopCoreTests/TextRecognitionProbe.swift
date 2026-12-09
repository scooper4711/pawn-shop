import CoreGraphics
import Vision
import ArtExtractionTestSupport

/// Whether Vision reads text on this machine, found by reading a word it should always read. GitHub's macOS 27
/// virtual machines read nothing (their log says "IOServiceMatchingfailed for: AppleM2ScalerParavirtDriver"), while
/// our Macs and GitHub's macOS 26 machines read it. Tests that need text recognition are enabled by this.
let textRecognitionWorks: Bool = {
    guard let image = wordImage("DAGGER") else { return false }
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = false
    try? VNImageRequestHandler(cgImage: image).perform([request])
    return (request.results ?? []).contains { $0.topCandidates(1).first?.string.contains("DAGGER") == true }
}()

private func wordImage(_ word: String) -> CGImage? {
    guard let context = CGContext(data: nil, width: 300, height: 100, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
    context.setFillColor(CGColor(gray: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: 300, height: 100))
    context.setFillColor(CGColor(gray: 0, alpha: 1))
    drawText(context, word, at: CGPoint(x: 20, y: 35), size: 30)
    return context.makeImage()
}
