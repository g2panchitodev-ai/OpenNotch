import CoreGraphics
import Foundation
import ImageIO

public struct AmbientTint: Sendable, Equatable {
    public let red: Double
    public let green: Double
    public let blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = min(max(red, 0), 1)
        self.green = min(max(green, 0), 1)
        self.blue = min(max(blue, 0), 1)
    }

    public static let neutral = AmbientTint(red: 0.72, green: 0.78, blue: 0.92)
}

public struct CachedArtwork: Sendable {
    public let url: String
    public let image: CGImage
    public let tint: AmbientTint

    public init(url: String, image: CGImage, tint: AmbientTint) {
        self.url = url
        self.image = image
        self.tint = tint
    }
}

private final class ArtworkCacheBox: NSObject {
    let artwork: CachedArtwork
    init(_ artwork: CachedArtwork) {
        self.artwork = artwork
    }
}

/// Security validator enforcing HTTPS-only, Spotify CDN host allowlisting,
/// and rejection of credentials or non-standard ports to prevent SSRF / local file reads (SEC-01).
public enum ArtworkURLValidator {
    public static let allowedRootDomains: [String] = [
        "scdn.co",
        "spotifycdn.com",
    ]
    public static let maxPayloadBytes: Int = 5 * 1024 * 1024 // 5 MB hard cap

    public static func validatedURL(from urlString: String?) -> URL? {
        guard let urlString, !urlString.isEmpty, let url = URL(string: urlString) else {
            return nil
        }

        // Security best practice (SEC-01): require HTTPS to prevent cleartext MITM and local file:// reads.
        guard url.scheme?.lowercased() == "https" else {
            return nil
        }

        // Reject embedded credentials and non-HTTPS ports to avoid URL-parser spoofing / port probing.
        guard url.user == nil, url.password == nil else {
            return nil
        }
        if let port = url.port, port != 443 {
            return nil
        }

        guard let host = url.host?.lowercased(), !host.isEmpty else {
            return nil
        }

        // Boundary-safe domain suffix matching prevents spoofed domains like "evilscdn.co".
        let isAllowedHost = allowedRootDomains.contains { domain in
            host == domain || host.hasSuffix("." + domain)
        }
        guard isAllowedHost else {
            return nil
        }

        return url
    }
}

/// Ultra-low-RAM artwork loader using ImageIO thumbnail downsampling (max 128x128px)
/// and a strictly bounded NSCache (8 items / 2 MB hard cap).
public actor ArtworkCacheService {
    private let cache: NSCache<NSString, ArtworkCacheBox>
    private let session: URLSession
    private var inFlight: [String: Task<CachedArtwork?, Never>] = [:]

    public init() {
        let cache = NSCache<NSString, ArtworkCacheBox>()
        cache.countLimit = 8
        cache.totalCostLimit = 2 * 1024 * 1024
        self.cache = cache

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 4.0
        config.timeoutIntervalForResource = 6.0
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: config)
    }

    public func artwork(for urlString: String?) async -> CachedArtwork? {
        guard let url = ArtworkURLValidator.validatedURL(from: urlString),
              let urlString
        else {
            return nil
        }

        let key = urlString as NSString
        if let hit = cache.object(forKey: key) {
            return hit.artwork
        }

        if let existingTask = inFlight[urlString] {
            return await existingTask.value
        }

        let task = Task<CachedArtwork?, Never>(priority: .utility) { [session] in
            do {
                let (data, response) = try await session.data(from: url)
                guard let http = response as? HTTPURLResponse,
                      (200...299).contains(http.statusCode)
                else {
                    return nil
                }

                // Security best practice (SEC-01): enforce response content-type and max payload size
                // before decoding bytes in ImageIO to prevent oversized memory spikes or non-image parsing.
                if let contentType = http.value(forHTTPHeaderField: "Content-Type")?.lowercased(),
                   !contentType.hasPrefix("image/")
                {
                    return nil
                }
                if http.expectedContentLength > Int64(ArtworkURLValidator.maxPayloadBytes) {
                    return nil
                }
                guard !data.isEmpty, data.count <= ArtworkURLValidator.maxPayloadBytes else {
                    return nil
                }

                guard let thumbnail = Self.downsampleThumbnail(data: data, maxPixelSize: 128) else {
                    return nil
                }
                let tint = Self.extractAmbientTint(from: thumbnail)
                return CachedArtwork(url: urlString, image: thumbnail, tint: tint)
            } catch {
                return nil
            }
        }

        inFlight[urlString] = task
        let result = await task.value
        inFlight[urlString] = nil

        if let result {
            let cost = result.image.bytesPerRow * result.image.height
            cache.setObject(ArtworkCacheBox(result), forKey: key, cost: cost)
        }

        return result
    }

    public func clear() {
        cache.removeAllObjects()
    }

    private static func downsampleThumbnail(data: Data, maxPixelSize: Int) -> CGImage? {
        let sourceOptions: [CFString: Any] = [
            kCGImageSourceShouldCache: false
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) else {
            return nil
        }

        let thumbnailOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions as CFDictionary)
    }

    private static func extractAmbientTint(from image: CGImage) -> AmbientTint {
        let dim = 8
        let bytesPerPixel = 4
        let bytesPerRow = dim * bytesPerPixel
        var pixels = [UInt8](repeating: 0, count: dim * bytesPerRow)

        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: &pixels,
                  width: dim,
                  height: dim,
                  bitsPerComponent: 8,
                  bytesPerRow: bytesPerRow,
                  space: colorSpace,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              )
        else {
            return .neutral
        }

        context.interpolationQuality = .low
        context.draw(image, in: CGRect(x: 0, y: 0, width: dim, height: dim))

        var weightedR = 0.0
        var weightedG = 0.0
        var weightedB = 0.0
        var totalWeight = 0.0

        for idx in stride(from: 0, to: pixels.count, by: bytesPerPixel) {
            let r = Double(pixels[idx]) / 255.0
            let g = Double(pixels[idx + 1]) / 255.0
            let b = Double(pixels[idx + 2]) / 255.0
            let maxC = max(r, max(g, b))
            let minC = min(r, min(g, b))
            let saturation = maxC > 0 ? (maxC - minC) / maxC : 0
            let brightness = maxC

            // Favor vivid, mid-bright tones for a tasteful Apple-style aura
            guard brightness > 0.14 else { continue }
            let weight = 0.25 + saturation * 1.6
            weightedR += r * weight
            weightedG += g * weight
            weightedB += b * weight
            totalWeight += weight
        }

        guard totalWeight > 0 else { return .neutral }
        let avgR = weightedR / totalWeight
        let avgG = weightedG / totalWeight
        let avgB = weightedB / totalWeight

        // Lift slightly so very dark album art still yields a delicate ambient sheen
        let maxComponent = max(avgR, max(avgG, avgB))
        let lift = maxComponent < 0.45 && maxComponent > 0.01 ? (0.45 / maxComponent) : 1.0
        return AmbientTint(
            red: min(1.0, avgR * lift),
            green: min(1.0, avgG * lift),
            blue: min(1.0, avgB * lift)
        )
    }
}
