import Foundation

protocol CLICodec {
    static func arguments(_ web: Bool) -> [String]
    static func input(_ prompt: String) throws -> Data
    static func decode(_ data: Data, web: Bool, ok: Bool) throws -> String
}

extension CLICodec {
    static func input(_ prompt: String) throws -> Data { Data(prompt.utf8) }
    static func events(_ data: Data) -> some Sequence<[String: Any]> {
        data.split(separator: 10).lazy.compactMap { line in
            try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any]
        }
    }
    static func answer(_ text: String, searched: Bool, web: Bool) -> String {
        if web && (!searched || !text.contains("https://")) { return L10n.noEvidence + text }
        return text
    }
}
