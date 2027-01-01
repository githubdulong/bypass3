import Foundation

/// 双语支持：系统语言以 zh 开头时显示中文，其余一律显示英文。
enum L10n {
    static let isChinese: Bool = Locale.preferredLanguages.first?.hasPrefix("zh") ?? false

    static func t(_ zh: String, _ en: String) -> String {
        isChinese ? zh : en
    }
}
