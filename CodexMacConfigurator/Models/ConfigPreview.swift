import Foundation

struct ConfigPreview: Equatable {
    let summaryLines: [String]
    let configTomlBefore: String
    let configTomlAfter: String
    let authJSONBefore: String
    let authJSONAfter: String
}
