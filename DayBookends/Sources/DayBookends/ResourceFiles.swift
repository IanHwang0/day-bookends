import Foundation

/// Finds this package's own files.
///
/// `Bundle.module` stops the app when it can't find its bundle, and it only looks
/// next to `Contents/` and in this Mac's build folder. A signed .app keeps
/// resources in `Contents/Resources`, so on a buyer's Mac the first greeting
/// would crash. Here a missing file only means no chime or the script lettering.
enum ResourceFiles {
    static let bundleName = "DayBookends_DayBookends.bundle"

    static func url(_ name: String, _ ext: String, searching folders: [URL]? = nil) -> URL? {
        for folder in folders ?? defaultFolders {
            if let bundle = Bundle(url: folder.appendingPathComponent(bundleName)),
               let url = bundle.url(forResource: name, withExtension: ext) {
                return url
            }
        }
        return nil
    }

    private static var defaultFolders: [URL] {
        let code = Bundle(for: Marker.self)
        return [
            Bundle.main.resourceURL,                       // a packaged .app
            Bundle.main.bundleURL,                         // `swift run`
            code.resourceURL,                              // inside a framework
            code.bundleURL.deletingLastPathComponent(),    // `swift test`
        ].compactMap { $0 }
    }

    private final class Marker {}
}
