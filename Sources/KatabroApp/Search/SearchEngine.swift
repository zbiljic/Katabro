import Foundation
import KatabroCore

nonisolated struct SearchEngine: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let name: String
    let urlTemplate: String

    enum ValidationError: String, Error, LocalizedError {
        case name = "Enter a name of 1–80 characters."
        case template = """
        Use an absolute HTTP(S) URL with one %s in a query value, without credentials or a fragment. \
        Percent-encode other special characters.
        """
        case query = "Use non-empty search text containing at most 2,000 UTF-8 bytes."
        case destination = "The search URL is too long or invalid."

        var errorDescription: String? {
            rawValue
        }
    }

    func validate() throws {
        guard
            !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            name.count <= 80,
            name == name.trimmingCharacters(in: .whitespacesAndNewlines)
        else { throw ValidationError.name }
        _ = try templateComponents()
    }

    // shortcut: custom engines support GET query-value templates only; extend for path or POST engines when a concrete provider requires it.
    private func templateComponents() throws -> URLComponents {
        let marker = "KatabroSearchPlaceholder"
        guard
            urlTemplate.utf8.count <= 4096,
            !urlTemplate.contains(marker),
            !urlTemplate.unicodeScalars.contains(where: {
                CharacterSet.whitespacesAndNewlines.union(.controlCharacters).contains($0)
            }),
            urlTemplate.components(separatedBy: "%s").count == 2
        else { throw ValidationError.template }
        let raw = urlTemplate.replacingOccurrences(of: "%s", with: marker)
        let bytes = Array(raw.utf8)
        for index in bytes.indices where bytes[index] == 37 {
            guard
                index + 2 < bytes.count,
                bytes[(index + 1) ... (index + 2)].allSatisfy({
                    (48 ... 57).contains($0) || (65 ... 70).contains($0) || (97 ... 102).contains($0)
                })
            else { throw ValidationError.template }
        }
        guard
            let components = URLComponents(string: raw, encodingInvalidCharacters: false),
            ["http", "https"].contains(components.scheme?.lowercased() ?? ""),
            let host = components.host, !host.isEmpty,
            components.percentEncodedUser == nil, components.percentEncodedPassword == nil,
            components.percentEncodedFragment == nil,
            components.port.map({ (1 ... 65535).contains($0) }) ?? (components.rangeOfPort == nil),
            let items = components.queryItems,
            items.filter({ $0.value?.contains(marker) == true }).count == 1,
            !items.contains(where: { $0.name.contains(marker) }),
            !(components.percentEncodedPath.contains(marker)),
            !host.contains(marker),
            components.url != nil
        else { throw ValidationError.template }
        return components
    }

    func destination(for text: String) throws -> IncomingURL {
        try validate()
        let query = text.split { $0.isWhitespace }.joined(separator: " ")
        guard !query.isEmpty, query.utf8.count <= 2000 else { throw ValidationError.query }
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: allowed) else {
            throw ValidationError.query
        }
        let raw = urlTemplate.replacingOccurrences(of: "%s", with: encoded)
        let template = try templateComponents()
        guard
            raw.utf8.count <= 8192,
            let final = URLComponents(string: raw, encodingInvalidCharacters: false),
            final.scheme == template.scheme, final.host == template.host,
            final.port == template.port, final.percentEncodedPath == template.percentEncodedPath,
            let destination = try? IncomingURL(raw),
            destination.url.absoluteString.utf8.count <= 8192
        else {
            throw ValidationError.destination
        }
        return destination
    }

    static let builtIns: [Self] = [
        Self(id: "builtin.baidu", name: "Baidu", urlTemplate: "https://www.baidu.com/s?ie=utf-8&wd=%s"),
        Self(id: "builtin.bing", name: "Bing", urlTemplate: "https://www.bing.com/search?q=%s"),
        Self(id: "builtin.brave", name: "Brave Search", urlTemplate: "https://search.brave.com/search?q=%s"),
        Self(id: "builtin.duckduckgo", name: "DuckDuckGo", urlTemplate: "https://duckduckgo.com/?q=%s"),
        Self(id: "builtin.ecosia", name: "Ecosia", urlTemplate: "https://www.ecosia.org/search?q=%s"),
        Self(id: "builtin.google", name: "Google", urlTemplate: "https://www.google.com/search?q=%s"),
        Self(id: "builtin.kagi", name: "Kagi", urlTemplate: "https://kagi.com/search?q=%s"),
        Self(id: "builtin.mojeek", name: "Mojeek", urlTemplate: "https://www.mojeek.com/search?q=%s"),
        Self(id: "builtin.qwant", name: "Qwant", urlTemplate: "https://www.qwant.com/?q=%s"),
        Self(id: "builtin.startpage", name: "Startpage", urlTemplate: "https://www.startpage.com/do/dsearch?query=%s"),
        Self(id: "builtin.yahoo", name: "Yahoo", urlTemplate: "https://search.yahoo.com/search?p=%s"),
        Self(id: "builtin.yandex", name: "Yandex", urlTemplate: "https://yandex.com/search/?text=%s"),
        Self(id: "builtin.you", name: "You.com", urlTemplate: "https://you.com/search?q=%s"),
    ]
}
