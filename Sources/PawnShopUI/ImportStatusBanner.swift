import SwiftUI

/// Shows which PDF is being imported, or that an export or a print waits for pictures from iCloud.
struct ImportStatusBanner: View {
    @Environment(LibraryModel.self) private var library

    var body: some View {
        if library.isWaitingForPictures {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Getting pictures from iCloud…")
            }
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
            .padding()
        } else if let progress = library.importProgress {
            VStack(alignment: .leading, spacing: 4) {
                Text("Importing \(progress.fileName)").lineLimit(1)
                ProgressView(value: Double(progress.done), total: Double(progress.total))
                Text("\(progress.done) of \(progress.total) PDFs").font(.caption).foregroundStyle(.secondary)
            }
            .padding(12)
            .frame(width: 360)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
            .padding()
        }
    }
}
