import CoreTransferable
import Foundation
import UniformTypeIdentifiers

extension UTType {
    /// Declared in Satellite-Info.plist so .opml files open in the app.
    static let opml = UTType(importedAs: "org.opml.opml", conformingTo: .xml)
}

/// Generated lazily when shared, so the exported OPML always reflects the current list of sources.
struct OPMLDocument: Transferable, Sendable {
    let data: Data

    @MainActor
    init(sources: [Source]) {
        let text = OPML.export(sources.map { ($0.title, $0.feedURL) }, title: "Sites I follow in Satellite")
        self.data = Data(text.utf8)
    }

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .opml) { document in
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("Satellite Sources.opml")
            try document.data.write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}
