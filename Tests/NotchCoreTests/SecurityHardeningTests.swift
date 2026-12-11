import Foundation
import Testing
@testable import NotchCore

@Suite("Security Hardening (SEC-01 & SEC-03)")
struct SecurityHardeningTests {
    @Test("SEC-01 accepts valid HTTPS Spotify CDN artwork URLs")
    func acceptsValidSpotifyCDNURLs() {
        let validURLs = [
            "https://i.scdn.co/image/ab67616d0000b273e8b066f70c206551210d902b",
            "https://mosaic.scdn.co/640/ab67616d00001e02",
            "https://image-cdn-ak.spotifycdn.com/image/ab67706c0000da84",
            "https://i.scdn.co:443/image/test.jpg",
        ]
        for raw in validURLs {
            #expect(ArtworkURLValidator.validatedURL(from: raw) != nil)
        }
    }

    @Test("SEC-01 rejects non-HTTPS schemes, local files, loopback, spoofed suffixes, credentials and non-443 ports")
    func rejectsUnsafeArtworkURLs() {
        let unsafeURLs: [String?] = [
            nil,
            "",
            "http://i.scdn.co/image/plaintext.jpg",
            "file:///etc/passwd",
            "https://127.0.0.1/secret",
            "https://localhost/image.png",
            "https://evilscdn.co/image.jpg",
            "https://scdn.co.attacker.example/image.jpg",
            "https://evilspotifycdn.com/image.jpg",
            "https://user:pass@i.scdn.co/image.jpg",
            "https://i.scdn.co:8443/image.jpg",
            "javascript:alert(1)",
        ]
        for raw in unsafeURLs {
            #expect(ArtworkURLValidator.validatedURL(from: raw) == nil)
        }
    }

    @Test("SEC-03 rejects non-finite seek values and clamps valid bounds")
    func sanitizesSeekSeconds() {
        #expect(SpotifyService.sanitizedSeekSeconds(.nan) == nil)
        #expect(SpotifyService.sanitizedSeekSeconds(.infinity) == nil)
        #expect(SpotifyService.sanitizedSeekSeconds(-.infinity) == nil)

        #expect(SpotifyService.sanitizedSeekSeconds(-12.5) == 0)
        #expect(SpotifyService.sanitizedSeekSeconds(123.45) == 123.45)
        #expect(SpotifyService.sanitizedSeekSeconds(200_000) == 86_400)
    }
}
