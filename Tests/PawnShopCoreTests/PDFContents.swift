import ArtExtraction
import CoreGraphics
import Foundation
import ImageIO

/// Everything a PDF file holds, found by walking its objects from the catalog, whether its pages show it or not.
final class PDFContents {
    private(set) var images: [CGImage] = []
    private(set) var forms = 0
    private(set) var fonts = 0
    /// The keys of the file's information dictionary.
    private(set) var details: Set<String> = []
    private var streams: [Data] = []
    private var seen: Set<UnsafeRawPointer> = []
    private let file: Data

    init(_ data: Data) {
        file = data
        guard let provider = CGDataProvider(data: data as CFData), let document = CGPDFDocument(provider)
        else { return }
        if let catalog = document.catalog { walk(catalog) }
        if let info = document.info { Self.entries(of: info).forEach { details.insert($0.key) } }
    }

    /// How many pixels of all the pictures are clearly "red" or "blue".
    func count(of color: String) -> Int {
        images.reduce(0) { sum, image in
            let canvas = Canvas(size: CGSize(width: 120, height: 120 * image.height / image.width))
            canvas.context.draw(image, in: CGRect(origin: .zero, size: canvas.size))
            let rows = 0..<Int(canvas.size.height)
            return sum + rows.reduce(0) { found, row in
                found + (0..<120).filter { canvas.color(atX: $0, y: row) == color }.count
            }
        }
    }

    /// Whether a picture in the file says where it was taken.
    var hasPictureWithLocation: Bool {
        streams.contains { data in
            guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let details = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
            else { return false }
            return details[kCGImagePropertyGPSDictionary] != nil
        }
    }

    func holds(_ text: String) -> Bool {
        ([file] + streams).contains { data in
            [String.Encoding.utf8, .utf16BigEndian, .utf16LittleEndian].contains { encoding in
                text.data(using: encoding).map { data.range(of: $0) != nil } ?? false
            }
        }
    }

    private func walk(_ dictionary: CGPDFDictionaryRef) {
        guard seen.insert(Self.address(of: dictionary)).inserted else { return }
        // A font's descendant is a part of it, not one more.
        if Self.name("Type", in: dictionary) == "Font", Self.name("Subtype", in: dictionary) != "CIDFontType2",
           Self.name("Subtype", in: dictionary) != "CIDFontType0" { fonts += 1 }
        Self.entries(of: dictionary).forEach { walk($0.value) }
    }

    private func walk(_ object: CGPDFObjectRef) {
        var dictionary: CGPDFDictionaryRef?, array: CGPDFArrayRef?, stream: CGPDFStreamRef?
        switch CGPDFObjectGetType(object) {
        case .dictionary:
            if CGPDFObjectGetValue(object, .dictionary, &dictionary), let dictionary { walk(dictionary) }
        case .array:
            guard CGPDFObjectGetValue(object, .array, &array), let array else { return }
            for index in 0..<CGPDFArrayGetCount(array) {
                var item: CGPDFObjectRef?
                if CGPDFArrayGetObject(array, index, &item), let item { walk(item) }
            }
        case .stream:
            if CGPDFObjectGetValue(object, .stream, &stream), let stream { read(stream) }
        default:
            break
        }
    }

    private func read(_ stream: CGPDFStreamRef) {
        guard let dictionary = CGPDFStreamGetDictionary(stream), !seen.contains(Self.address(of: dictionary))
        else { return }
        let subtype = Self.name("Subtype", in: dictionary)
        if subtype == "Form" { forms += 1 }
        if subtype == "Image", let image = EmbeddedImage.maskedImage(of: stream) { images.append(image) }
        var format = CGPDFDataFormat.raw
        if let data = CGPDFStreamCopyData(stream, &format) { streams.append(data as Data) }
        walk(dictionary)
    }

    private static func address(of dictionary: CGPDFDictionaryRef) -> UnsafeRawPointer {
        unsafeBitCast(dictionary, to: UnsafeRawPointer.self)
    }

    private static func name(_ key: String, in dictionary: CGPDFDictionaryRef) -> String? {
        var name: UnsafePointer<CChar>?
        guard CGPDFDictionaryGetName(dictionary, key, &name) else { return nil }
        return name.map { String(cString: $0) }
    }

    private static func entries(of dictionary: CGPDFDictionaryRef) -> [(key: String, value: CGPDFObjectRef)] {
        var found: [(key: String, value: CGPDFObjectRef)] = []
        CGPDFDictionaryApplyBlock(dictionary, { key, value, _ in
            found.append((String(cString: key), value))
            return true
        }, nil)
        return found
    }
}
