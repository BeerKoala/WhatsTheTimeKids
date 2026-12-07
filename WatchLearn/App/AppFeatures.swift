import Foundation

/// Build-time switch for the online AI features: talking to the Time Hero,
/// the Hero Lab, Sign in with Apple and every setting that belongs to them.
///
/// Off by default, so the app is a plain offline clock trainer. To turn the
/// features on, set `WATCHLEARN_AI_FEATURES = YES` in `Config/App.xcconfig`
/// or in your local `Secrets.xcconfig`. The code stays compiled either way.
enum AppFeatures {
    static let isAIEnabled: Bool = {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--ai-features-off") { return false }
        // The UI tests exercise the voice coach and the Hero Lab.
        if arguments.contains("--ui-testing") { return true }
        #endif
        let value = Bundle.main.object(forInfoDictionaryKey: "WatchLearnAIFeatures") as? String
        return value?.uppercased() == "YES"
    }()
}
