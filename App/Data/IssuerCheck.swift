import CryptoKit
import Foundation
import Security

/// Accepts the API's certificate only if it was issued by Let's Encrypt, the authority
/// ransomware.live uses. The roots are matched by fingerprint, not by name: anyone can
/// create a certificate authority with the same name.
///
/// If the server moves to another authority, installed apps stop loading data until
/// they are updated, so add the new root here first.
final class IssuerCheck: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    /// SHA-256 of the public keys of the Internet Security Research Group's roots. A key
    /// stays the same whether a root is self-signed or cross-signed, so this holds
    /// whichever path the system builds to it.
    private static let roots: Set<String> = [
        "C5+lpZ7tcVwmwQIMcRtPbsQtWLABXhQzejna0wHFr8M=", // ISRG Root X1
        "diGVwiVYbubAI3RW4hB9xU8e/CH2GnkuvVFZE8zmgzI=", // ISRG Root X2
        "sCkq5UWXjg+7mKu9lMhhYF5bGLsy7VI/UNW3tccdR7w=", // Root YE
    ]

    /// True once a connection was refused because of its issuer.
    private(set) var rejected = false

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    didReceive challenge: URLAuthenticationChallenge) async
        -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let trust = challenge.protectionSpace.serverTrust else { return (.performDefaultHandling, nil) }

        #if DEBUG && targetEnvironment(simulator)
        // Development Macs may sit behind a proxy that inspects traffic. Never in a release.
        return (.performDefaultHandling, nil)
        #endif

        // The usual checks (validity, host name, trusted chain) still have to pass.
        if SecTrustEvaluateWithError(trust, nil),
           let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate],
           chain.contains(where: { Self.publicKeyPin($0).map(Self.roots.contains) ?? false }) {
            return (.useCredential, URLCredential(trust: trust))
        }
        rejected = true
        return (.cancelAuthenticationChallenge, nil)
    }

    /// The usual "pin": the hash of the certificate's SubjectPublicKeyInfo. The system
    /// returns the bare key, so the fixed header for its type is put back first.
    static func publicKeyPin(_ certificate: SecCertificate) -> String? {
        guard let key = SecCertificateCopyKey(certificate),
              let raw = SecKeyCopyExternalRepresentation(key, nil) as Data? else { return nil }
        let header: [UInt8]
        switch raw.count {
        case 97: // EC P-384
            header = [0x30, 0x76, 0x30, 0x10, 0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02, 0x01,
                      0x06, 0x05, 0x2b, 0x81, 0x04, 0x00, 0x22, 0x03, 0x62, 0x00]
        case 526: // RSA 4096
            header = [0x30, 0x82, 0x02, 0x22, 0x30, 0x0d, 0x06, 0x09, 0x2a, 0x86, 0x48, 0x86, 0xf7,
                      0x0d, 0x01, 0x01, 0x01, 0x05, 0x00, 0x03, 0x82, 0x02, 0x0f, 0x00]
        default: return nil
        }
        return Data(SHA256.hash(data: Data(header) + raw)).base64EncodedString()
    }
}
