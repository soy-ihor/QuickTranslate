import Foundation

enum Settings {
    private static let closeOnCopyKey = "CloseOnCopy"

    static var closeOnCopy: Bool {
        get { UserDefaults.standard.object(forKey: closeOnCopyKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: closeOnCopyKey) }
    }
}
