import AppKit
import Foundation

// MARK: - Apple-Policy-Compliant macOS Update Engine

public enum MacUpdateStatus: Equatable, Sendable {
    case idle
    case checking
    case upToDate(currentVersion: String)
    case managedByMacAppStore(currentVersion: String)
    case updateAvailable(MacReleaseUpdateInfo)
    case failed(String)

    public var hasUpdate: Bool {
        if case .updateAvailable = self { return true }
        return false
    }
}

public struct MacReleaseUpdateInfo: Equatable, Sendable {
    public let currentVersion: String
    public let latestVersion: String
    public let isPrerelease: Bool
    public let releasePageURL: URL
    public let dmgDownloadURL: URL?
    public let releaseNotes: String

    public init(
        currentVersion: String,
        latestVersion: String,
        isPrerelease: Bool,
        releasePageURL: URL,
        dmgDownloadURL: URL?,
        releaseNotes: String
    ) {
        self.currentVersion = currentVersion
        self.latestVersion = latestVersion
        self.isPrerelease = isPrerelease
        self.releasePageURL = releasePageURL
        self.dmgDownloadURL = dmgDownloadURL
        self.releaseNotes = releaseNotes
    }
}

/// Full Semantic Versioning comparator supporting pre-release identifiers (`2.0.0-beta.1 < 2.0.0-beta.2 < 2.0.0`).
public enum MacSemanticVersion {
    public static func isNewer(candidate: String, than current: String) -> Bool {
        compare(candidate, current) > 0
    }

    public static func compare(_ lhsRaw: String, _ rhsRaw: String) -> Int {
        let lhs = parse(lhsRaw)
        let rhs = parse(rhsRaw)

        let maxCore = max(lhs.core.count, rhs.core.count)
        for idx in 0..<maxCore {
            let a = idx < lhs.core.count ? lhs.core[idx] : 0
            let b = idx < rhs.core.count ? rhs.core[idx] : 0
            if a != b { return a > b ? 1 : -1 }
        }

        // Per SemVer 2.0.0: a normal version (empty pre-release) has higher precedence than a pre-release version
        if lhs.prerelease.isEmpty && rhs.prerelease.isEmpty { return 0 }
        if lhs.prerelease.isEmpty { return 1 }
        if rhs.prerelease.isEmpty { return -1 }

        let maxPre = max(lhs.prerelease.count, rhs.prerelease.count)
        for idx in 0..<maxPre {
            if idx >= lhs.prerelease.count { return -1 }
            if idx >= rhs.prerelease.count { return 1 }
            let segA = lhs.prerelease[idx]
            let segB = rhs.prerelease[idx]
            if segA == segB { continue }
            if let numA = Int(segA), let numB = Int(segB) {
                return numA > numB ? 1 : -1
            }
            return segA.localizedStandardCompare(segB) == .orderedDescending ? 1 : -1
        }
        return 0
    }

    private static func parse(_ raw: String) -> (core: [Int], prerelease: [String]) {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("v") || cleaned.hasPrefix("V") {
            cleaned.removeFirst()
        }
        if let plusIdx = cleaned.firstIndex(of: "+") {
            cleaned = String(cleaned[..<plusIdx])
        }
        let parts = cleaned.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let core = parts[0].split(separator: ".").map { Int($0) ?? 0 }
        let prerelease: [String]
        if parts.count > 1 && !parts[1].isEmpty {
            prerelease = parts[1].split(separator: ".").map(String.init)
        } else {
            prerelease = []
        }
        return (core, prerelease)
    }
}

/// Apple App Store Guideline 2.5.2 & macOS Gatekeeper / XProtect compliant update checker:
/// - Mac App Store builds (`_MASReceipt/receipt` present) never check external servers or offer external downloads;
///   they delegate 100% to the Mac App Store.
/// - Direct / Developer-ID / GitHub builds query read-only HTTPS GitHub Releases metadata and open verified `.dmg`
///   or release URLs in the user's browser so macOS Gatekeeper & XProtect verify every download natively.
public enum MacUpdateService {
    public static let allowedReleasePrefix = "https://github.com/petrosvassiliou/ArcImage/releases"
    private static let releasesListAPI = "https://api.github.com/repos/petrosvassiliou/ArcImage/releases?per_page=10"

    public static var currentAppVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "2.0.0-beta.3"
    }

    /// Detects whether this build was installed through the Mac App Store (Apple Review Guideline 2.5.2 compliance).
    public static func isMacAppStoreBuild(bundle: Bundle = .main) -> Bool {
        let receiptURL = bundle.bundleURL.appendingPathComponent("Contents/_MASReceipt/receipt")
        return FileManager.default.fileExists(atPath: receiptURL.path)
    }

    public static func checkForUpdates(
        currentVersion: String = currentAppVersion,
        includeBeta: Bool,
        isAppStoreBuild: Bool = isMacAppStoreBuild()
    ) async -> MacUpdateStatus {
        if isAppStoreBuild {
            return .managedByMacAppStore(currentVersion: currentVersion)
        }

        guard let endpoint = URL(string: releasesListAPI) else {
            return .failed("Invalid update URL.")
        }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "GET"
        request.timeoutInterval = 10
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("ArcImage-macOS/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                let code = (response as? HTTPURLResponse)?.statusCode ?? -1
                return .failed("HTTP \(code)")
            }
            return parseReleasesJSON(data: data, currentVersion: currentVersion, includeBeta: includeBeta)
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    public static func parseReleasesJSON(
        data: Data,
        currentVersion: String,
        includeBeta: Bool
    ) -> MacUpdateStatus {
        guard let array = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return .failed("Unable to parse release metadata.")
        }

        var bestCandidate: MacReleaseUpdateInfo?

        for item in array {
            let isDraft = (item["draft"] as? Bool) ?? false
            if isDraft { continue }

            let isPrerelease = (item["prerelease"] as? Bool) ?? false
            if isPrerelease && !includeBeta { continue }

            guard let tagName = (item["tag_name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  let htmlURLStr = (item["html_url"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  htmlURLStr.hasPrefix(allowedReleasePrefix),
                  let releasePageURL = URL(string: htmlURLStr) else {
                continue
            }

            let cleanVersion = tagName.hasPrefix("v") || tagName.hasPrefix("V")
                ? String(tagName.dropFirst())
                : tagName
            guard !cleanVersion.isEmpty else { continue }

            guard MacSemanticVersion.isNewer(candidate: cleanVersion, than: currentVersion) else {
                continue
            }

            if let existing = bestCandidate,
               !MacSemanticVersion.isNewer(candidate: cleanVersion, than: existing.latestVersion) {
                continue
            }

            // Locate verified macOS .dmg asset if attached
            var dmgURL: URL?
            if let assets = item["assets"] as? [[String: Any]] {
                for asset in assets {
                    if let name = asset["name"] as? String,
                       name.lowercased().hasSuffix(".dmg"),
                       let dlStr = asset["browser_download_url"] as? String,
                       dlStr.hasPrefix(allowedReleasePrefix),
                       let parsedURL = URL(string: dlStr) {
                        dmgURL = parsedURL
                        break
                    }
                }
            }

            let notes = ((item["body"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            bestCandidate = MacReleaseUpdateInfo(
                currentVersion: currentVersion,
                latestVersion: cleanVersion,
                isPrerelease: isPrerelease,
                releasePageURL: releasePageURL,
                dmgDownloadURL: dmgURL,
                releaseNotes: String(notes.prefix(600))
            )
        }

        if let bestCandidate {
            return .updateAvailable(bestCandidate)
        }
        return .upToDate(currentVersion: currentVersion)
    }

    @MainActor
    public static func openVerifiedUpdate(_ info: MacReleaseUpdateInfo) {
        // Open the release page (or verified .dmg via browser) so macOS Gatekeeper & XProtect verify the download
        let target = info.dmgDownloadURL ?? info.releasePageURL
        guard target.absoluteString.hasPrefix(allowedReleasePrefix) else { return }
        NSWorkspace.shared.open(target)
    }

    @MainActor
    public static func openMacAppStoreUpdates() {
        if let url = URL(string: "macappstore://showUpdatesPage") {
            NSWorkspace.shared.open(url)
        }
    }
}
