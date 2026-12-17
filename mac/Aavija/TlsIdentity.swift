import Foundation
import Security

/// Generates and caches a self-signed RSA-2048 X.509 certificate + SecIdentity
/// in the app's keychain for TLS server sockets (`MacListener`).
enum TlsIdentity {
    private static let label = "com.aartiq.aavija.mac.tls"

    static func loadOrCreate() -> (identity: SecIdentity, fingerprintHex: String)? {
        if let existing = findExisting() {
            return existing
        }
        return createAndStore()
    }

    private static func findExisting() -> (SecIdentity, String)? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassIdentity,
            kSecAttrLabel as String: label,
            kSecReturnRef as String: true,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let identity = item as! SecIdentity? else {
            return nil
        }
        var cert: SecCertificate?
        guard SecIdentityCopyCertificate(identity, &cert) == errSecSuccess, let cert else {
            return nil
        }
        let certData = SecCertificateCopyData(cert) as Data
        return (identity, Pairing.fingerprint(ofCertificateData: certData))
    }

    private static func createAndStore() -> (SecIdentity, String)? {
        let keyAttrs: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeRSA,
            kSecAttrKeySizeInBits as String: 2048,
            kSecAttrIsPermanent as String: true,
            kSecAttrLabel as String: label,
        ]
        var error: Unmanaged<CFError>?
        guard let privateKey = SecKeyCreateRandomKey(keyAttrs as CFDictionary, &error),
              let publicKey = SecKeyCopyPublicKey(privateKey),
              let pubKeyData = SecKeyCopyExternalRepresentation(publicKey, &error) as Data?
        else {
            return nil
        }

        guard let certDER = buildSelfSignedX509(privateKey: privateKey, publicKeyPKCS1: pubKeyData),
              let cert = SecCertificateCreateWithData(nil, certDER as CFData)
        else {
            return nil
        }

        let addCertQuery: [String: Any] = [
            kSecClass as String: kSecClassCertificate,
            kSecValueRef as String: cert,
            kSecAttrLabel as String: label,
        ]
        SecItemAdd(addCertQuery as CFDictionary, nil)

        var identity: SecIdentity?
        let idStatus = SecIdentityCreateWithCertificate(nil, cert, &identity)
        if idStatus == errSecSuccess, let identity {
            return (identity, Pairing.fingerprint(ofCertificateData: certDER))
        }
        return findExisting()
    }

    // MARK: - Minimal ASN.1 DER Self-Signed X.509 v3 Certificate

    private static func buildSelfSignedX509(privateKey: SecKey, publicKeyPKCS1: Data) -> Data? {
        let serial = Data([0x02, 0x08]) + withUnsafeBytes(of: UInt64.random(in: 1...UInt64.max).bigEndian) { Data($0) }
        let version = derTag(0xA0, derInteger(Data([0x02]))) // v3
        let sigAlg = sha256WithRSAAlgorithmIdentifier()
        let name = commonName("Aavija")
        let validity = derSequence(utcTime(Date(timeIntervalSinceNow: -86400)) + utcTime(Date(timeIntervalSinceNow: 86400 * 3650)))

        // SubjectPublicKeyInfo: SEQUENCE { AlgorithmIdentifier(rsaEncryption, NULL), BIT STRING(publicKeyPKCS1) }
        let rsaAlg = derSequence(derOID([1, 2, 840, 113549, 1, 1, 1]) + Data([0x05, 0x00]))
        let spki = derSequence(rsaAlg + derBitString(publicKeyPKCS1))

        let tbsCertificate = derSequence(version + serial + sigAlg + name + validity + name + spki)

        var sigErr: Unmanaged<CFError>?
        guard let signature = SecKeyCreateSignature(
            privateKey,
            .rsaSignatureMessagePKCS1v15SHA256,
            tbsCertificate as CFData,
            &sigErr
        ) as Data? else {
            return nil
        }

        return derSequence(tbsCertificate + sigAlg + derBitString(signature))
    }

    private static func sha256WithRSAAlgorithmIdentifier() -> Data {
        derSequence(derOID([1, 2, 840, 113549, 1, 1, 11]) + Data([0x05, 0x00]))
    }

    private static func commonName(_ cn: String) -> Data {
        let cnOID = derOID([2, 5, 4, 3])
        let cnVal = derTag(0x0C, Data(cn.utf8)) // UTF8String
        let attr = derSequence(cnOID + cnVal)
        let rdn = derTag(0x31, attr) // SET
        return derSequence(rdn)
    }

    private static func utcTime(_ date: Date) -> Data {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone(secondsFromGMT: 0)
        fmt.dateFormat = "yyMMddHHmmss'Z'"
        return derTag(0x17, Data(fmt.string(from: date).utf8))
    }

    private static func derSequence(_ content: Data) -> Data { derTag(0x30, content) }
    private static func derInteger(_ bytes: Data) -> Data {
        var b = bytes
        if let first = b.first, first >= 0x80 { b.insert(0x00, at: 0) }
        return derTag(0x02, b)
    }
    private static func derBitString(_ bytes: Data) -> Data {
        derTag(0x03, Data([0x00]) + bytes)
    }
    private static func derOID(_ arcs: [UInt]) -> Data {
        var out = Data()
        if arcs.count >= 2 {
            out.append(UInt8(arcs[0] * 40 + arcs[1]))
            for arc in arcs.dropFirst(2) {
                var v = arc
                var enc: [UInt8] = [UInt8(v & 0x7F)]
                v >>= 7
                while v > 0 {
                    enc.insert(UInt8((v & 0x7F) | 0x80), at: 0)
                    v >>= 7
                }
                out.append(contentsOf: enc)
            }
        }
        return derTag(0x06, out)
    }
    private static func derTag(_ tag: UInt8, _ content: Data) -> Data {
        var out = Data([tag])
        let len = content.count
        if len < 0x80 {
            out.append(UInt8(len))
        } else {
            var tmp: [UInt8] = []
            var v = len
            while v > 0 {
                tmp.insert(UInt8(v & 0xFF), at: 0)
                v >>= 8
            }
            out.append(UInt8(0x80 | tmp.count))
            out.append(contentsOf: tmp)
        }
        out.append(content)
        return out
    }
}
