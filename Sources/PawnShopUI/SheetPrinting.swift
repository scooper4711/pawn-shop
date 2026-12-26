import PawnShopCore
import SwiftUI
import TablesideShared

#if os(macOS)
import AppKit
import PDFKit

/// Page Setup and printing on the Mac.
@MainActor
enum SheetOutput {
    /// Shows Page Setup for the sheet's paper and stores the result in the sheet, and as new sheets' paper.
    static func runPageSetup(for sheet: inout PawnSheet) {
        let info = sheet.settings.paper.printInfo()
        guard NSPageLayout().runModal(with: info) == NSApplication.ModalResponse.OK.rawValue else { return }
        guard let paper = PaperSetup(pageSetup: info) else { return }
        sheet.settings.paper = paper
        SheetPaperDefault().confirm(info)
    }

    /// Prints exactly as laid out: no scaling, rotation or extra margins.
    /// - Throws: `ActualSizePrintError` when the PDF can't be read, as on the iPad.
    static func print(_ data: Data, title: String, paper: PaperSetup) throws {
        guard let document = PDFDocument(data: data) else { throw ActualSizePrintError.unreadablePDF(title: title) }
        let info = paper.printInfo()
        info.topMargin = 0
        info.bottomMargin = 0
        info.leftMargin = 0
        info.rightMargin = 0
        info.isHorizontallyCentered = false
        info.isVerticallyCentered = false
        guard let operation = document.printOperation(for: info, scalingMode: .pageScaleNone, autoRotate: false)
        else { throw ActualSizePrintError.unreadablePDF(title: title) }
        operation.jobTitle = title
        operation.showsPrintPanel = true
        operation.showsProgressPanel = true
        // A sheet still attached to the window would take the print panel with it, so use the window itself.
        if let window = NSApp.keyWindow.map({ $0.sheetParent ?? $0 }) {
            operation.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
        } else {
            operation.run()
        }
    }
}

/// The inspector's paper: its size, and Page Setup to change it.
struct PaperControl: View {
    @Binding var sheet: PawnSheet

    var body: some View {
        Button("Page Setup…") { SheetOutput.runPageSetup(for: &sheet) }
            .waitsForPDF()
    }
}

#else
/// Printing on the iPad.
@MainActor
enum SheetOutput {
    /// Prints every page at 100%, asking the printer for the sheet's paper, turned for a landscape sheet.
    /// - Throws: `ActualSizePrintError` when the PDF can't be read.
    static func print(_ data: Data, title: String, paper: PaperSetup) throws {
        try ActualSizePrinter(paperSize: paper.paperSize).print(data, title: title)
    }
}

/// The inspector's paper. The iPad has no Page Setup, so the sizes are listed, each with a ¼ in margin.
struct PaperControl: View {
    @Binding var sheet: PawnSheet

    var body: some View {
        Menu("Paper") {
            Picker("Paper", selection: $sheet.settings.paper.named) {
                ForEach(StandardPaper.allCases) { Text($0.title).tag(Optional($0)) }
            }
        }
        .fixedSize()
    }
}
#endif
