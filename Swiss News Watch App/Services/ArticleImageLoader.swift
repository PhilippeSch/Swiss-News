import Foundation
import ImageIO
import UIKit

/// In-memory store of decoded, downsampled article images, so scrolling back to
/// a row neither re-downloads nor re-decodes its image.
///
/// `NSCache` is thread-safe and evicts under memory pressure, which matters far
/// more on a watch than holding onto every image.
final class ImageCache: @unchecked Sendable {
    static let shared = ImageCache()

    private let cache = NSCache<NSString, UIImage>()

    init(countLimit: Int = 80, totalCostLimit: Int = 12 * 1024 * 1024) {
        cache.countLimit = countLimit
        cache.totalCostLimit = totalCostLimit
    }

    func image(forKey key: String) -> UIImage? {
        cache.object(forKey: key as NSString)
    }

    func insert(_ image: UIImage, forKey key: String) {
        cache.setObject(image, forKey: key as NSString, cost: image.approximateBytes)
    }

    func removeAll() {
        cache.removeAllObjects()
    }
}

private extension UIImage {
    /// Rough decoded size, used as the cache cost.
    var approximateBytes: Int {
        guard let cgImage else { return 0 }
        return cgImage.height * cgImage.bytesPerRow
    }
}

enum ArticleImageLoader {
    /// Article images display at most ~200pt tall on the widest watch; 400px
    /// covers that at 2x without decoding full-resolution press photos.
    static let maxPixelSize: CGFloat = 400

    enum LoadError: Error {
        case badResponse
        case undecodable
        /// No server answered.
        case noConnection
    }

    static func cacheKey(for url: URL) -> String {
        "\(url.absoluteString)|\(Int(maxPixelSize))"
    }

    /// Downloads and downsamples in one step. Not actor-isolated, so the decode
    /// stays off the main actor.
    static func load(
        _ url: URL,
        using session: URLSession? = nil,
        savingTo store: URLCache = AppURLSession.imageStore
    ) async throws -> UIImage {
        let session = session ?? AppURLSession.default
        // Some servers have no JPEG variant, but send a JPEG under the WebP name.
        if let jpegURL = jpegVariant(of: url) {
            do {
                return try await fetch(jpegURL, using: session, savingTo: store)
            } catch LoadError.noConnection {
                throw LoadError.noConnection
            } catch {
                try Task.checkCancellation()
            }
        }
        return try await fetch(url, using: session, savingTo: store)
    }

    /// An image that was shown before. Never touches the network.
    static func saved(_ url: URL, in store: URLCache = AppURLSession.imageStore) -> UIImage? {
        for address in [jpegVariant(of: url), url].compactMap({ $0 }) {
            if let data = store.cachedResponse(for: request(for: address))?.data,
               let image = downsample(data, maxPixelSize: maxPixelSize) {
                return image
            }
        }
        return nil
    }

    private static func request(for url: URL) -> URLRequest {
        URLRequest(url: url, timeoutInterval: Constants.Network.interactiveTimeoutInterval)
    }

    /// watchOS cannot decode WebP, so ask the server for a JPEG instead. The
    /// format is either the file extension or, at The Local, an `@webp` marker.
    private static func jpegVariant(of url: URL) -> URL? {
        let address = url.absoluteString
        guard address.hasSuffix(".webp") || address.hasSuffix("@webp") else { return nil }
        return URL(string: address.dropLast("webp".count) + "jpg")
    }

    private static func fetch(
        _ url: URL, using session: URLSession, savingTo store: URLCache
    ) async throws -> UIImage {
        let request = request(for: url)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError where error.isConnectionFailure {
            throw LoadError.noConnection
        }

        guard let http = response as? HTTPURLResponse else { throw LoadError.noConnection }
        guard http.statusCode == 200 else { throw LoadError.badResponse }

        guard let image = downsample(data, maxPixelSize: maxPixelSize) else {
            throw LoadError.undecodable
        }
        store.storeCachedResponse(CachedURLResponse(response: response, data: data), for: request)
        return image
    }

    /// Decodes straight to display size via ImageIO, so a 2000px press photo
    /// never becomes a full-size bitmap in memory.
    static func downsample(_ data: Data, maxPixelSize: CGFloat) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else {
            return nil
        }

        let thumbnailOptions = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ] as CFDictionary

        guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions) else {
            return nil
        }
        return UIImage(cgImage: thumbnail)
    }
}
