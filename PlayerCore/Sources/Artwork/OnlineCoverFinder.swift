import Foundation

/// Finds album covers on the internet: the Cover Art Archive when the release id is
/// known, then the iTunes Search API.
///
/// A grid asks for dozens of covers at once and asks again every time a tile scrolls
/// back, so each album is looked up once: found covers go to the disk cache, and albums
/// nobody has a cover for are remembered until the app quits. Lookups stay under Apple's
/// limit of about 20 a minute, and all stop for a while after one that got no proper
/// answer (offline, or over the limit after all).
public actor OnlineCoverFinder {
    struct Cover {
        var data: Data
        var source: ArtworkSource
    }

    private let network: any NetworkFetching
    private let cache: ArtworkCache?
    private let lookupLimit: Int
    private let lookupWindow: Duration
    private let retryDelay: Duration

    private var withoutCover: Set<ArtworkRequest.AlbumKey> = []
    private var running: [ArtworkRequest.AlbumKey: Task<Cover?, Never>] = [:]
    /// When each lookup of the last ``lookupWindow`` started, oldest first.
    private var recentLookups: [ContinuousClock.Instant] = []
    private var pausedUntil = ContinuousClock.now

    /// - Parameters:
    ///   - cache: Where found covers are kept. Only covers from the internet go there.
    ///   - lookupLimit: Lookups allowed to start within any `lookupWindow`.
    ///   - retryDelay: How long to stop after a lookup that got no proper answer.
    public init(
        network: any NetworkFetching = URLSessionNetworkFetcher(),
        cache: ArtworkCache? = nil,
        lookupLimit: Int = 20,
        lookupWindow: Duration = .seconds(60),
        retryDelay: Duration = .seconds(60)
    ) {
        self.network = network
        self.cache = cache
        self.lookupLimit = lookupLimit
        self.lookupWindow = lookupWindow
        self.retryDelay = retryDelay
    }

    /// The cover of the album `key` names, waiting for a free slot if need be. Cancelling
    /// the caller gives up its place in the queue but never a lookup already sent.
    func cover(for key: ArtworkRequest.AlbumKey, releaseMBID: String?) async -> Cover? {
        guard !key.artist.isEmpty, !key.album.isEmpty else { return nil }
        while !Task.isCancelled {
            if let kept = await cache?.cachedArtwork(for: key) {
                return Cover(data: kept.data, source: .cache)
            }
            let now = ContinuousClock.now
            guard !withoutCover.contains(key), now >= pausedUntil else { return nil }
            if let lookup = running[key] { return await lookup.value }

            recentLookups.removeAll { $0.duration(to: now) >= lookupWindow }
            if let oldest = recentLookups.first, recentLookups.count >= lookupLimit {
                try? await Task.sleep(until: oldest + lookupWindow, clock: .continuous)
                continue
            }
            recentLookups.append(now)
            let lookup = Task { await lookUp(key, releaseMBID: releaseMBID) }
            running[key] = lookup
            return await lookup.value
        }
        return nil
    }

    private func lookUp(_ key: ArtworkRequest.AlbumKey, releaseMBID: String?) async -> Cover? {
        defer { running[key] = nil }
        do {
            guard let cover = try await fetch(key, releaseMBID: releaseMBID) else {
                withoutCover.insert(key)
                return nil
            }
            _ = try? await cache?.store(data: cover.data, source: cover.source, for: key)
            return cover
        } catch {
            pausedUntil = .now + retryDelay
            return nil
        }
    }

    /// `nil` when every source answered and none has the cover.
    private func fetch(_ key: ArtworkRequest.AlbumKey, releaseMBID: String?) async throws -> Cover? {
        if let releaseMBID, !releaseMBID.isEmpty,
           let url = URL(string: "https://coverartarchive.org/release/\(releaseMBID)/front"),
           let image = try await image(at: url)
        {
            return Cover(data: image, source: .coverArtArchive)
        }
        guard let searchURL = ItunesAlbumSearch.url(for: key) else { return nil }
        let (response, status) = try await network.data(from: searchURL)
        guard status == 200 else { throw ArtworkError.httpStatus(status) }
        guard let coverURL = try ItunesAlbumSearch.coverURL(in: response, for: key),
              let image = try await image(at: coverURL)
        else { return nil }
        return Cover(data: image, source: .itunes)
    }

    private func image(at url: URL) async throws -> Data? {
        let (data, status) = try await network.data(from: url)
        guard status == 200, ArtworkImageProcessing.pixelSize(of: data) != nil else { return nil }
        return data
    }
}
