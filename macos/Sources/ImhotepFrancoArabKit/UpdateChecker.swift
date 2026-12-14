import Foundation

/// A single GitHub Release entry decoded from `/repos/{owner}/{repo}/releases`.
public struct GitHubReleaseAsset: Codable, Equatable, Sendable {
    public let name: String
    public let browserDownloadUrl: String

    enum CodingKeys: String, CodingKey {
        case name
        case browserDownloadUrl = "browser_download_url"
    }

    public init(name: String, browserDownloadUrl: String) {
        self.name = name
        self.browserDownloadUrl = browserDownloadUrl
    }
}

public struct GitHubRelease: Codable, Equatable, Sendable {
    public let tagName: String
    public let name: String?
    public let htmlUrl: String
    public let draft: Bool
    public let prerelease: Bool
    public let body: String?
    public let assets: [GitHubReleaseAsset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name
        case htmlUrl = "html_url"
        case draft
        case prerelease
        case body
        case assets
    }

    public init(
        tagName: String,
        name: String? = nil,
        htmlUrl: String,
        draft: Bool = false,
        prerelease: Bool = false,
        body: String? = nil,
        assets: [GitHubReleaseAsset] = []
    ) {
        self.tagName = tagName
        self.name = name
        self.htmlUrl = htmlUrl
        self.draft = draft
        self.prerelease = prerelease
        self.body = body
        self.assets = assets
    }
}

public struct ReleaseInfo: Equatable, Sendable {
    public let version: String
    public let tagName: String
    public let title: String
    public let downloadURL: URL
    public let releasePageURL: URL
}

public enum UpdateCheckOutcome: Equatable, Sendable {
    case updateAvailable(ReleaseInfo)
    case upToDate(currentVersion: String)
    case failed(String)
}

/// User-initiated GitHub Releases update checker scoped strictly to a single platform
/// (e.g., `macos-v*` tags for macOS, ignoring `windows-v*`, `linux-v*`, `android-v*`).
///
/// Never runs automatically in the background; invoked only when the user clicks
/// "Check for Updates..." in the Menu Bar or Settings.
public enum UpdateChecker {
    public static let defaultRepo = "Imhotep-Tech/ImhotepFrancoArab"
    public static let macOSPrefix = "macos-v"

    /// Current app version from `Info.plist` (`CFBundleShortVersionString`), defaulting to `"0.1.0"`.
    public static var currentAppVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0.1.0"
    }

    /// Extract the semantic version for `platformPrefix` (e.g. `"macos-v"`).
    /// Also accepts legacy unprefixed `vX.Y.Z` tags for macOS, while rejecting other platforms' tags
    /// (such as `windows-v*`, `linux-v*`, `android-v*`, `core-v*`).
    public static func extractVersion(
        fromTag tag: String,
        platformPrefix: String = macOSPrefix,
        allowLegacyBareV: Bool = true
    ) -> String? {
        let lower = tag.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if lower.hasPrefix(platformPrefix.lowercased()) {
            let ver = String(lower.dropFirst(platformPrefix.count))
            return parseSemVer(ver) != nil ? ver : nil
        }
        if allowLegacyBareV && lower.hasPrefix("v") {
            let ver = String(lower.dropFirst(1))
            return parseSemVer(ver) != nil ? ver : nil
        }
        return nil
    }

    /// Parse `"X.Y.Z"` (or `"X.Y"`) into `(major, minor, patch)`.
    public static func parseSemVer(_ version: String) -> (Int, Int, Int)? {
        let cleaned = version.split(separator: "-").first.map(String.init) ?? version
        let parts = cleaned.split(separator: ".").compactMap { Int($0) }
        guard parts.count >= 2 && parts.count <= 3 else { return nil }
        return (parts[0], parts[1], parts.count == 3 ? parts[2] : 0)
    }

    /// Returns `true` if `candidate` is strictly newer than `current`.
    public static func isNewer(_ candidate: String, than current: String) -> Bool {
        guard let a = parseSemVer(candidate), let b = parseSemVer(current) else {
            return false
        }
        if a.0 != b.0 { return a.0 > b.0 }
        if a.1 != b.1 { return a.1 > b.1 }
        return a.2 > b.2
    }

    /// Pick the newest matching release for `platformPrefix` from a list of GitHub releases.
    public static func latestRelease(
        in releases: [GitHubRelease],
        platformPrefix: String = macOSPrefix,
        allowLegacyBareV: Bool = true
    ) -> ReleaseInfo? {
        var best: (ver: String, release: GitHubRelease)? = nil

        for rel in releases where !rel.draft && !rel.prerelease {
            guard let ver = extractVersion(
                fromTag: rel.tagName,
                platformPrefix: platformPrefix,
                allowLegacyBareV: allowLegacyBareV
            ) else {
                continue
            }
            if let existing = best {
                if isNewer(ver, than: existing.ver) {
                    best = (ver, rel)
                }
            } else {
                best = (ver, rel)
            }
        }

        guard let winner = best,
              let pageURL = URL(string: winner.release.htmlUrl)
        else {
            return nil
        }

        // Prefer .dmg asset, then .zip asset, otherwise fall back to the GitHub Release page
        let preferredAsset =
            winner.release.assets.first(where: { $0.name.lowercased().hasSuffix(".dmg") }) ??
            winner.release.assets.first(where: { $0.name.lowercased().hasSuffix(".zip") })

        let downloadURL = preferredAsset.flatMap { URL(string: $0.browserDownloadUrl) } ?? pageURL

        return ReleaseInfo(
            version: winner.ver,
            tagName: winner.release.tagName,
            title: winner.release.name ?? winner.release.tagName,
            downloadURL: downloadURL,
            releasePageURL: pageURL
        )
    }

    /// Query GitHub Releases for the latest macOS release and compare with `currentVersion`.
    public static func checkForUpdates(
        currentVersion: String = currentAppVersion,
        repo: String = defaultRepo,
        platformPrefix: String = macOSPrefix
    ) async -> UpdateCheckOutcome {
        guard let url = URL(string: "https://api.github.com/repos/\(repo)/releases?per_page=25") else {
            return .failed("Invalid GitHub Releases URL.")
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("ImhotepFrancoArab/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                return .failed("GitHub API returned HTTP \(http.statusCode).")
            }
            let releases = try JSONDecoder().decode([GitHubRelease].self, from: data)
            if let latest = latestRelease(in: releases, platformPrefix: platformPrefix),
               isNewer(latest.version, than: currentVersion) {
                return .updateAvailable(latest)
            }
            return .upToDate(currentVersion: currentVersion)
        } catch {
            return .failed("Could not reach GitHub Releases (\(error.localizedDescription)).")
        }
    }
}
