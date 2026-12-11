// A machine whose disk is encrypted (LUKS2 in Linux; the agent's `unlock`
// has the whole of it). The app's part is the keys. The volume has two:
// a random one kept in this Mac's keychain and given to Linux's initramfs
// after Touch ID, and a passphrase the person chose, asked for here when
// the keychain has no key or Touch ID does not answer. The passphrase
// opens the disk anywhere; the keychain's key is this Mac's convenience
// and can be forgotten.
//
// The requests come from underlayd as `disk` bridge messages (a number,
// the verb, the volume, the attempt) and are answered with `disk-keys`
// (the number, then keys in hex); the agent says what the disk is
// (`disk-state`) and how setting it up went (`disk-prepared`). A volume
// whose encryption was interrupted is finished with this Mac's key
// alone; the start that finishes it asks for the passphrase
// (`passphrase`) to add.
import AppKit
import LocalAuthentication
import Security

final class DiskLock: ObservableObject {
    static let shared = DiskLock()

    enum State: Equatable {
        case unknown, plain
        case preparing(String)
        /// Set up; the next start encrypts.
        case pending(String)
        case encrypting(Int)
        case encrypted(String)
        case failed(String)
    }

    @Published var state = State.unknown
    enum KeyStatus {
        case absent, available, unreadable
    }

    @Published private(set) var keyStatus = KeyStatus.absent
    /// Shows the settings' Machine page: the only place that says how far
    /// an encryption is while Linux's screen has nothing on it.
    var show: () -> Void = {}

    /// The passphrase of a volume about to be made, until it is.
    private var chosen: [String: Data] = [:]
    private static let service = "io.github.crewzusa0905.omahatch.disk"
    private static let legacyService = "io.github.seg6.underlay.disk"

    private static func query(_ volume: String, service: String = DiskLock.service) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: volume]
    }

    @discardableResult
    private static func deleteKey(for volume: String, service: String = DiskLock.service) -> Bool {
        let status = SecItemDelete(query(volume, service: service) as CFDictionary)
        if status == errSecSuccess || status == errSecItemNotFound { return true }
        NSLog("OmaHatch: could not remove a disk key (Keychain status %d)", status)
        return false
    }

    private static func lookupKey(for volume: String) -> (key: Data?, status: KeyStatus) {
        var status = KeyStatus.absent
        for svc in [service, legacyService] {
            var q = query(volume, service: svc)
            q[kSecReturnData] = true
            q[kSecMatchLimit] = kSecMatchLimitOne
            var out: CFTypeRef?
            let result = SecItemCopyMatching(q as CFDictionary, &out)
            if result == errSecSuccess, let data = out as? Data {
                return (data, .available)
            }
            if result != errSecItemNotFound { status = .unreadable }
        }
        return (nil, status)
    }

    private static func store(_ key: Data, for volume: String) -> Bool {
        var q = query(volume)
        q[kSecValueData] = key
        q[kSecAttrLabel] = "OmaHatch: the key of Linux's disk"
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }

    private static func hex(_ d: Data) -> String { d.map { String(format: "%02x", $0) }.joined() }

    private static func isVolume(_ s: String) -> Bool {
        s.count == 36 && s.allSatisfy { $0.isHexDigit || $0 == "-" }
    }

    /// Room the Mac needs free while a disk of this size is encrypted: all
    /// of it is written once, and what Linux does not use is given back.
    static func roomNeeded(diskBytes: Int64, usedBytes: Int64) -> Int64 { max(0, diskBytes - usedBytes) }

    static var roomFree: Int64 {
        let values = try? FileManager.default.homeDirectoryForCurrentUser.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return values?.volumeAvailableCapacityForImportantUsage ?? 0
    }

    // The person's part.

    /// Sets the running machine up to encrypt its disk at the next start.
    func encrypt(passphrase: String) {
        let volume = UUID().uuidString.lowercased()
        var key = Data(count: 64)
        let made = key.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 64, $0.baseAddress!) }
        guard made == errSecSuccess, DiskLock.store(key, for: volume) else {
            state = .failed("The Mac's keychain would not keep the key.")
            return
        }
        chosen[volume] = Data(passphrase.utf8)
        state = .preparing(volume)
        Bridge.post("disk-prepare", [volume])
    }

    /// Takes this Mac's key out of the keychain; the passphrase is then
    /// the only way in.
    func forgetKey() -> Bool {
        guard case .encrypted(let volume) = state else { return false }
        let currentRemoved = DiskLock.deleteKey(for: volume)
        let legacyRemoved = DiskLock.deleteKey(for: volume, service: DiskLock.legacyService)
        let removed = currentRemoved && legacyRemoved
        keyStatus = removed ? .absent : .unreadable
        return removed
    }

    // The agent's part.

    func said(_ f: [String]) {
        if f.first == "luks", f.count > 1, DiskLock.isVolume(f[1]) {
            state = .encrypted(f[1])
            keyStatus = DiskLock.lookupKey(for: f[1]).status
        } else if f.first == "plain" {
            // Unless one is on its way.
            switch state {
            case .preparing, .pending: break
            default: state = .plain
            }
        }
    }

    func prepared(_ f: [String]) {
        guard f.count >= 2, case .preparing(let volume) = state, f[0] == volume else { return }
        if f[1] == "ok" {
            state = .pending(volume)
        } else {
            DiskLock.deleteKey(for: volume)
            chosen[volume] = nil
            state = .failed(String(f[1].prefix(200)))
        }
    }

    // The initramfs's part, by way of underlayd.

    func asked(_ f: [String]) {
        guard f.count >= 3, DiskLock.isVolume(f[2]) else { return }
        let (id, verb, volume) = (f[0], f[1], f[2])
        let extra = f.count > 3 ? f[3] : ""
        let answer = { (keys: [Data]) in Bridge.post("disk-keys", [id] + keys.map(DiskLock.hex)) }
        switch verb {
        case "progress":
            if case .encrypting = state {} else { show() }
            state = .encrypting(min(100, Int(extra) ?? 0))
        case "encrypted", "opened":
            chosen[volume] = nil
            state = .encrypted(volume)
            keyStatus = DiskLock.lookupKey(for: volume).status
        case "failed":
            state = .failed("Linux could not finish encrypting; its console log says why.")
        case "encrypt":
            if let passphrase = chosen[volume], let key = DiskLock.lookupKey(for: volume).key {
                answer([key, passphrase])
            } else {
                // Asked for in an earlier run of the app: Linux starts as
                // it was, and the settings offer it again.
                if chosen.removeValue(forKey: volume) != nil { DiskLock.deleteKey(for: volume) }
                state = .plain
                answer([])
            }
        case "passphrase":
            // A volume whose encryption Linux finished at a later start
            // than it began, when it could not add the passphrase: the one
            // chosen, if this run of the app still has it, or a new one.
            if let passphrase = chosen[volume] {
                answer([passphrase])
            } else {
                answer(newPassphrase().map { [$0] } ?? [])
            }
        case "unlock":
            let attempt = Int(extra) ?? 1
            if attempt == 1, let key = DiskLock.lookupKey(for: volume).key {
                touch { ok in
                    if ok { answer([key]) } else { answer(self.passphrase(again: false).map { [$0] } ?? []) }
                }
            } else {
                answer(passphrase(again: attempt > 1 && DiskLock.lookupKey(for: volume).key == nil || attempt > 2).map { [$0] } ?? [])
            }
        default: break
        }
    }

    /// A finger, for the keychain's key. No sensor, none enrolled, or the
    /// prompt dismissed: no.
    private func touch(_ done: @escaping (Bool) -> Void) {
        let context = LAContext()
        context.localizedFallbackTitle = ""
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else { return done(false) }
        NSApp.activate(ignoringOtherApps: true)
        context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: "unlock Linux's disk") { ok, _ in
            DispatchQueue.main.async { done(ok) }
        }
    }

    /// A passphrase chosen now, typed twice; nil if the person would
    /// rather not (Linux asks again at its next start).
    private func newPassphrase() -> Data? {
        var problem = ""
        while true {
            let alert = NSAlert()
            alert.messageText = "Choose a passphrase for Linux's disk"
            alert.informativeText = "Its encryption was interrupted, so the passphrase chosen for it was not added. Until one is, only this Mac's key opens the disk. Nothing can recover the passphrase: without it and without this Mac's key, what is on the disk is gone." + problem
            let first = NSSecureTextField(frame: NSRect(x: 0, y: 32, width: 260, height: 24))
            first.placeholderString = "Passphrase"
            let second = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
            second.placeholderString = "Again"
            let fields = NSView(frame: NSRect(x: 0, y: 0, width: 260, height: 56))
            fields.addSubview(first)
            fields.addSubview(second)
            first.nextKeyView = second
            alert.accessoryView = fields
            alert.addButton(withTitle: "Add Passphrase")
            alert.addButton(withTitle: "Not Now")
            alert.window.initialFirstResponder = first
            NSApp.activate(ignoringOtherApps: true)
            guard alert.runModal() == .alertFirstButtonReturn else { return nil }
            if first.stringValue.count >= 8, first.stringValue == second.stringValue {
                return Data(first.stringValue.utf8)
            }
            problem = "\n\nThe two did not match, or it was shorter than 8 characters."
        }
    }

    private func passphrase(again: Bool) -> Data? {
        let alert = NSAlert()
        alert.messageText = again ? "That did not open Linux's disk" : "Linux's disk is locked"
        alert.informativeText = "Type the passphrase it was encrypted with."
        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        alert.accessoryView = field
        alert.addButton(withTitle: "Unlock")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn, !field.stringValue.isEmpty else { return nil }
        return Data(field.stringValue.utf8)
    }
}
