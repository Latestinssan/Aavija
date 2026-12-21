import Foundation
import Security
#if os(iOS)
import CommonCrypto
import CryptoKit
#endif

/// Generates and caches a self-signed RSA-2048 X.509 certificate + SecIdentity
/// for TLS server sockets (`MacListener`).
///
/// macOS stores the identity in the keychain. iOS cannot use
/// `SecIdentityCreateWithCertificate`, so it wraps the key and certificate in a
/// PKCS#12 blob, imports it with `SecPKCS12Import`, and caches the blob in the
/// app container so the identity (and its fingerprint) survives relaunches.
enum TlsIdentity {
    private static let label = "com.aartiq.aavija.mac.tls"

    static func loadOrCreate() -> (identity: SecIdentity, fingerprintHex: String)? {
        #if os(iOS)
        return loadOrCreateIOS()
        #else
        if let existing = findExisting() {
            return existing
        }
        return createAndStore()
        #endif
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

    #if !os(iOS)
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
    #endif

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

    // MARK: - iOS: build a PKCS#12 identity

    #if os(iOS)
    private static var p12URL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Aavija", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("tls_identity.p12")
    }

    private static func loadOrCreateIOS() -> (SecIdentity, String)? {
        if let existing = findExisting() {
            NSLog("Aavija: reusing keychain TLS identity")
            return existing
        }
        // Re-import the cached blob so the fingerprint stays stable.
        if let data = try? Data(contentsOf: p12URL),
           let identity = importP12(data),
           let fingerprint = fingerprint(of: identity) {
            NSLog("Aavija: re-imported cached TLS identity")
            return (identity, fingerprint)
        }
        let created = createAndStoreIOS()
        NSLog("Aavija: created TLS identity (success=%d)", created == nil ? 0 : 1)
        return created
    }

    private static func fingerprint(of identity: SecIdentity) -> String? {
        var cert: SecCertificate?
        guard SecIdentityCopyCertificate(identity, &cert) == errSecSuccess, let cert else { return nil }
        return Pairing.fingerprint(ofCertificateData: SecCertificateCopyData(cert) as Data)
    }

    private static func importP12(_ data: Data) -> SecIdentity? {
        var items: CFArray?
        let options: [String: Any] = [kSecImportExportPassphrase as String: ""]
        guard SecPKCS12Import(data as CFData, options as CFDictionary, &items) == errSecSuccess,
              let array = items as? [[String: Any]],
              let value = array.first?[kSecImportItemIdentity as String]
        else { return nil }
        return (value as! SecIdentity)
    }

    private static func importStatus(_ data: Data) -> OSStatus {
        var items: CFArray?
        let options: [String: Any] = [kSecImportExportPassphrase as String: ""]
        return SecPKCS12Import(data as CFData, options as CFDictionary, &items)
    }

    private static func createAndStoreIOS() -> (SecIdentity, String)? {
        let keyAttrs: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeRSA,
            kSecAttrKeySizeInBits as String: 2048,
            kSecAttrIsPermanent as String: false,
        ]
        var error: Unmanaged<CFError>?
        guard let privateKey = SecKeyCreateRandomKey(keyAttrs as CFDictionary, &error) else {
            NSLog("Aavija: p12 key generation failed")
            return nil
        }
        guard let publicKey = SecKeyCopyPublicKey(privateKey),
              let pubKeyData = SecKeyCopyExternalRepresentation(publicKey, &error) as Data?,
              let privKeyData = SecKeyCopyExternalRepresentation(privateKey, &error) as Data?
        else {
            NSLog("Aavija: p12 key export failed")
            return nil
        }
        guard let certDER = buildSelfSignedX509(privateKey: privateKey, publicKeyPKCS1: pubKeyData) else {
            NSLog("Aavija: p12 certificate build failed")
            return nil
        }

        // macOS and iOS disagree on how an empty password is encoded for the
        // MAC/key derivation, so try both conventions once at creation time.
        let passwordVariants: [[UInt8]] = [[], [0x00, 0x00]]
        for password in passwordVariants {
            let p12 = buildPKCS12(certDER: certDER, pkcs1: privKeyData, password: password)
            if let identity = importP12(p12) {
                try? p12.write(to: p12URL, options: [.atomic, .completeFileProtection])
                NSLog("Aavija: p12 identity created")
                return (identity, Pairing.fingerprint(ofCertificateData: certDER))
            }
            NSLog("Aavija: p12 import variant failed (status=%d)", importStatus(p12))
        }
        return nil
    }

    /// Minimal PKCS#12 (PFX) with a certificate bag and a 3DES-shrouded key bag,
    /// plus a SHA-1 MAC. This is the standard shape `SecPKCS12Import` accepts.
    private static func buildPKCS12(certDER: Data, pkcs1: Data, password: [UInt8]) -> Data {
        let localKeyId = Data((0..<16).map { _ in UInt8.random(in: 0...255) })
        func attrs() -> Data {
            let friendly = derSequence(derOID([1, 2, 840, 113549, 1, 9, 20])
                + derTag(0x31, bmpString("Aavija")))
            let keyId = derSequence(derOID([1, 2, 840, 113549, 1, 9, 21])
                + derTag(0x31, derTag(0x04, localKeyId)))
            return derTag(0x31, friendly + keyId)
        }

        let certBag = derSequence(derOID([1, 2, 840, 113549, 1, 9, 22, 1])
            + derTag(0xA0, derTag(0x04, certDER)))
        let certSafeBag = derSequence(derOID([1, 2, 840, 113549, 1, 12, 10, 1, 3])
            + derTag(0xA0, certBag) + attrs())

        let rsaAlg = derSequence(derOID([1, 2, 840, 113549, 1, 1, 1]) + Data([0x05, 0x00]))
        let pkcs8 = derSequence(derInteger(Data([0])) + rsaAlg + derTag(0x04, pkcs1))
        let keySalt = [UInt8]((0..<8).map { _ in UInt8.random(in: 0...255) })
        let iterations = 1024
        let keyKey = p12KDF(password: password, salt: keySalt, id: 1, iterations: iterations, size: 24)
        let keyIV = p12KDF(password: password, salt: keySalt, id: 2, iterations: iterations, size: 8)
        guard let shroudedBytes = tripleDES(pkcs8, key: Data(keyKey), iv: Data(keyIV)) else {
            return Data()
        }
        let pbeParams = derSequence(derTag(0x04, Data(keySalt)) + derInteger(Data([0x04, 0x00])))
        let pbeAlg = derSequence(derOID([1, 2, 840, 113549, 1, 12, 1, 3]) + pbeParams)
        let shrouded = derSequence(pbeAlg + derTag(0x04, shroudedBytes))
        let keySafeBag = derSequence(derOID([1, 2, 840, 113549, 1, 12, 10, 1, 2])
            + derTag(0xA0, shrouded) + attrs())

        let dataOID = derOID([1, 2, 840, 113549, 1, 7, 1])
        let authSafe = derSequence(derSequence(dataOID
            + derTag(0xA0, derTag(0x04, derSequence(certSafeBag + keySafeBag)))))

        let macSalt = [UInt8]((0..<8).map { _ in UInt8.random(in: 0...255) })
        let macKey = p12KDF(password: password, salt: macSalt, id: 3, iterations: iterations, size: 20)
        let mac = HMAC<Insecure.SHA1>.authenticationCode(
            for: authSafe, using: SymmetricKey(data: Data(macKey)))
        let digestInfo = derSequence(
            derSequence(derOID([1, 3, 14, 3, 2, 26]) + Data([0x05, 0x00])) + derTag(0x04, Data(mac)))
        let macData = derSequence(digestInfo + derTag(0x04, Data(macSalt))
            + derInteger(Data([0x04, 0x00])))

        return derSequence(derInteger(Data([3]))
            + derSequence(dataOID + derTag(0xA0, derTag(0x04, authSafe))) + macData)
    }

    /// RFC 7292 Appendix B key derivation.
    private static func p12KDF(password: [UInt8], salt: [UInt8], id: UInt8, iterations: Int, size: Int) -> [UInt8] {
        let v = 64
        let diversifier = [UInt8](repeating: id, count: v)
        func pad(_ source: [UInt8]) -> [UInt8] {
            if source.isEmpty { return [] }
            let target = ((source.count + v - 1) / v) * v
            var out: [UInt8] = []
            while out.count < target { out += source }
            return Array(out.prefix(target))
        }
        var i = pad(salt) + pad(password)
        var a: [UInt8] = []
        while a.count < size {
            var hash = Array(Insecure.SHA1.hash(data: Data(diversifier + i)))
            if iterations > 1 {
                for _ in 1..<iterations { hash = Array(Insecure.SHA1.hash(data: Data(hash))) }
            }
            a += hash
            var b: [UInt8] = []
            while b.count < v { b += hash }
            b = Array(b.prefix(v))
            var j = 0
            while j < i.count {
                var carry = 1
                for k in stride(from: j + v - 1, through: j, by: -1) {
                    let sum = Int(i[k]) + Int(b[k - j]) + carry
                    i[k] = UInt8(sum & 0xFF)
                    carry = sum >> 8
                }
                j += v
            }
        }
        return Array(a.prefix(size))
    }

    private static func tripleDES(_ data: Data, key: Data, iv: Data) -> Data? {
        var out = [UInt8](repeating: 0, count: data.count + 8)
        var moved = 0
        let status = key.withUnsafeBytes { keyBytes in
            iv.withUnsafeBytes { ivBytes in
                data.withUnsafeBytes { dataBytes in
                    CCCrypt(CCOperation(kCCEncrypt), CCAlgorithm(kCCAlgorithm3DES),
                            CCOptions(kCCOptionPKCS7Padding),
                            keyBytes.baseAddress, key.count, ivBytes.baseAddress,
                            dataBytes.baseAddress, data.count, &out, out.count, &moved)
                }
            }
        }
        guard status == kCCSuccess else { return nil }
        return Data(out.prefix(moved))
    }

    private static func bmpString(_ value: String) -> Data {
        var data = Data()
        for unit in value.utf16 {
            data.append(UInt8(unit >> 8))
            data.append(UInt8(unit & 0xFF))
        }
        return derTag(0x1E, data)
    }
    #endif
}
