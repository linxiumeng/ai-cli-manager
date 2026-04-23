import Foundation

private final class ModuleCompatibleBundleFinder {}

extension Bundle {
    static var moduleCompatible: Bundle {
        #if SWIFT_PACKAGE
        return .module
        #else
        let candidates = [
            Bundle.main,
            Bundle(for: ModuleCompatibleBundleFinder.self)
        ] + Bundle.allBundles + Bundle.allFrameworks

        for bundle in candidates {
            if bundle.url(forResource: "BuiltInNodes", withExtension: "json") != nil {
                return bundle
            }
        }

        return .main
        #endif
    }
}
