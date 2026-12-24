import CoreGraphics
import Foundation
import ImageIO
import TablesideShared
import UniformTypeIdentifiers

public enum PawnTaggingError: Error, Equatable, CustomStringConvertible {
    /// Ollama isn't running, or can't be reached.
    case unreachable(String)
    /// Ollama answered with an error, such as a model that isn't installed.
    case refused(String)
    /// The answer wasn't the list of tags asked for.
    case unreadableReply(String)
    case unencodableImage

    public var description: String {
        switch self {
        case .unreachable(let reason): "Tagging pawns failed: Ollama could not be reached (\(reason))"
        case .refused(let reason): "Tagging pawns failed: Ollama answered \"\(reason)\""
        case .unreadableReply(let reply): "Tagging pawns failed: the model's reply could not be read: \(reply)"
        case .unencodableImage: "Tagging pawns failed: the pawn's art could not be encoded"
        }
    }

    /// True when every pawn would fail the same way, so tagging should stop rather than go on.
    public var stopsTagging: Bool {
        switch self {
        case .unreachable, .refused: true
        case .unreadableReply, .unencodableImage: false
        }
    }
}

/// Describes a pawn's art in search keywords, asking a vision model that Ollama runs on this Mac.
public struct OllamaTagger: Sendable {
    public static let defaultModel = "gemma3:12b"
    public static let defaultEndpoint = URL(string: "http://localhost:11434")!

    public let model: String
    public let endpoint: URL
    let session: URLSession

    public init(model: String = defaultModel, endpoint: URL = defaultEndpoint, session: URLSession = .shared) {
        self.model = model
        self.endpoint = endpoint
        self.session = session
    }

    /// The user default that turns tagging on and off.
    public static let isOnKey = "tagsPawns"
    /// The user defaults that hold the model and the server's address, when the user changed them in Settings.
    public static let modelKey = "TaggingModel"
    public static let endpointKey = "OllamaURL"
    /// The guide to installing Ollama and choosing a model, which Settings links to.
    public static let guideURL = URL(string: "https://github.com/scooper4711/pawn-shop/blob/main/docs/tagging.md")!

    /// Whether to tag pawns: off until the user turns it on in Settings, as it needs Ollama installed.
    public static func isOn(in storage: any SettingsStorage) -> Bool {
        storage.bool(forKey: isOnKey)
    }

    /// The tagger the user set up in Settings, or the default one.
    public static func configured(by storage: any SettingsStorage) -> OllamaTagger {
        configured(model: storage.string(forKey: modelKey) ?? "",
                   address: storage.string(forKey: endpointKey) ?? "")
    }

    /// The tagger for a model's name and a server's address as typed; the default takes the place of an empty
    /// name, and of an address that is empty or isn't one.
    public static func configured(model: String, address: String) -> OllamaTagger {
        let name = model.trimmingCharacters(in: .whitespaces)
        return OllamaTagger(model: name.isEmpty ? defaultModel : name,
                            endpoint: endpoint(from: address) ?? defaultEndpoint)
    }

    /// The server at an address as typed, or nil when it isn't an http or https address with a host.
    public static func endpoint(from address: String) -> URL? {
        guard let url = URL(string: address.trimmingCharacters(in: .whitespaces)),
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""), url.host?.isEmpty == false
        else { return nil }
        return url
    }

    /// True when `other` asks the same model on the same server.
    public func matches(_ other: OllamaTagger) -> Bool {
        model == other.model && endpoint == other.endpoint
    }

    /// Why tagging stopped, with what the user can do about it.
    public func explanation(of error: PawnTaggingError) -> String {
        switch error {
        case .unreachable:
            "Ollama wasn't found at \(endpoint.absoluteString). Start Ollama, or install it as the guide describes."
        case .refused(let reason):
            "Ollama answered \"\(reason)\". Check that the model is installed: ollama pull \(model)"
        case .unreadableReply, .unencodableImage:
            error.description
        }
    }

    /// What tagging stores with a pawn's tags, to tag it again when the model or the prompts change.
    public var signature: String { TaggingPrompt.signature(model: model) }

    /// What to ask the model for.
    enum Question: Equatable {
        case tags(name: String, traits: [String])
        case tagsAndName

        var prompt: String {
            switch self {
            case .tags(let name, let traits): TaggingPrompt.named(name, traits: traits)
            case .tagsAndName: TaggingPrompt.unnamed
            }
        }

        /// The JSON schema the answer must follow.
        var format: [String: Any] {
            let tags: [String: Any] = ["type": "array", "items": ["type": "string"]]
            return self == .tagsAndName
                ? ["type": "object", "required": ["tags", "name"],
                   "properties": ["tags": tags, "name": ["type": "string"]]]
                : ["type": "object", "required": ["tags"], "properties": ["tags": tags]]
        }
    }

    /// Keywords for what `image` adds to the pawn's `name` and `traits`, which the model is told and which are
    /// left out of the answer, as search finds them anyway.
    public func tags(for image: CGImage, name: String, traits: [String] = []) async throws -> [String] {
        let reply = try await answer(.tags(name: name, traits: traits), about: image)
        return PawnTags.normalized(try Self.tags(fromReply: reply), name: name, traits: traits)
    }

    /// Keywords for what `image` shows, its ancestry or kind among them, and a name for it, for art printed
    /// without a name.
    public func tagsAndName(for image: CGImage) async throws -> PawnDescription {
        let reply = try await answer(.tagsAndName, about: image)
        let name = SuggestedName.normalized(try Self.name(fromReply: reply))
        guard !name.isEmpty else { throw PawnTaggingError.unreadableReply(Self.text(of: reply)) }
        return PawnDescription(tags: PawnTags.described(try Self.tags(fromReply: reply)), suggestedName: name)
    }

    private func answer(_ question: Question, about image: CGImage) async throws -> Data {
        let request = try request(for: Self.pngData(of: image), asking: question)
        do {
            return try await session.data(for: request).0
        } catch {
            throw PawnTaggingError.unreachable(error.localizedDescription)
        }
    }

    func request(for png: Data, asking question: Question) throws -> URLRequest {
        let body: [String: Any] = [
            "model": model, "prompt": question.prompt, "images": [png.base64EncodedString()], "stream": false,
            "format": question.format, "options": ["temperature": 0]
        ]
        var request = URLRequest(url: endpoint.appendingPathComponent("api/generate"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        request.timeoutInterval = 300
        return request
    }

    /// The tags in Ollama's reply: `{"response": "{\"tags\": [...]}"}`, or `{"error": "..."}`.
    static func tags(fromReply data: Data) throws -> [String] {
        guard let tags = try answer(fromReply: data)["tags"] as? [String] else {
            throw PawnTaggingError.unreadableReply(Self.text(of: data))
        }
        return tags
    }

    /// The name in Ollama's reply: `{"response": "{\"tags\": [...], \"name\": \"...\"}"}`.
    static func name(fromReply data: Data) throws -> String {
        guard let name = try answer(fromReply: data)["name"] as? String else {
            throw PawnTaggingError.unreadableReply(Self.text(of: data))
        }
        return name
    }

    /// A reply as text for an error message; a reply that isn't UTF-8 is described by its size.
    static func text(of reply: Data) -> String {
        String(bytes: reply, encoding: .utf8) ?? "\(reply.count) bytes that are not text"
    }

    /// The model's answer inside Ollama's reply, or the error Ollama answered with.
    private static func answer(fromReply data: Data) throws -> [String: Any] {
        let text = Self.text(of: data)
        guard let reply = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw PawnTaggingError.unreadableReply(text)
        }
        if let error = reply["error"] as? String { throw PawnTaggingError.refused(error) }
        guard let response = (reply["response"] as? String)?.data(using: .utf8),
              let answer = try? JSONSerialization.jsonObject(with: response) as? [String: Any]
        else { throw PawnTaggingError.unreadableReply(text) }
        return answer
    }

    static func pngData(of image: CGImage) throws -> Data {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else { throw PawnTaggingError.unencodableImage }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw PawnTaggingError.unencodableImage }
        return data as Data
    }
}

/// Search keywords describing what a pawn's art shows.
public enum PawnTags {
    /// Words that would describe every pawn, so they find nothing in particular.
    static let meaningless: Set<String> = ["fantasy", "character", "creature", "art", "artwork", "figure", "pawn",
                                           "standee", "illustration", "person", "tabletop", "game", "rpg",
                                           "roleplaying", "role-playing", "roleplaying game", "role-playing game",
                                           "tabletop rpg", "tabletop game"]

    /// Words for a gender, which tagging doesn't give.
    static let gendered: Set<String> = ["man", "woman", "male", "female", "boy", "girl"]

    /// A named pawn's keywords: lowercased and trimmed, once each, without meaningless or gendered words, and
    /// without those made up only of words of its name and traits, which search finds anyway.
    public static func normalized(_ tags: [String], name: String, traits: [String] = []) -> [String] {
        let known = Set(words(of: name) + traits.flatMap(words(of:)))
        return described(tags).filter { !words(of: $0).allSatisfy(known.contains) }
    }

    private static func words(of text: String) -> [String] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    /// An unnamed pawn's keywords: lowercased and trimmed, once each, without meaningless or gendered words.
    public static func described(_ tags: [String]) -> [String] {
        cleaned(tags).filter { !meaningless.contains($0) && !gendered.contains($0) }
    }

    /// Lowercased and trimmed, once each, without empty ones: the user's own tags are otherwise kept as typed.
    public static func cleaned(_ tags: [String]) -> [String] {
        var seen: Set<String> = []
        // The model sometimes runs two keywords together, as in "undead and dwarf".
        let separate = tags.flatMap { $0.components(separatedBy: " and ") }
        return separate.compactMap { tag in
            let clean = tag.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)).lowercased()
            guard !clean.isEmpty, seen.insert(clean).inserted else { return nil }
            return clean
        }
    }

    /// The tags in a comma-separated list, as the user types them.
    public static func parsed(_ text: String) -> [String] {
        cleaned(text.split(separator: ",").map(String.init))
    }
}

/// What the model saw in art printed without a name.
public struct PawnDescription: Equatable, Sendable {
    public var tags: [String]
    public var suggestedName: String
}

/// A name the model suggests for a pawn printed without one.
public enum SuggestedName {
    static let maximumWords = 3
    /// Words left in lowercase inside a name, as in "Captain of Guards".
    static let minorWords: Set<String> = ["a", "an", "and", "of", "the", "in", "on", "with"]

    /// At most three words, trimmed of punctuation and capitalized like a printed name.
    public static func normalized(_ name: String) -> String {
        let words = name.split(whereSeparator: \.isWhitespace)
            .map { $0.trimmingCharacters(in: .punctuationCharacters).lowercased() }
            .filter { !$0.isEmpty }
            .prefix(maximumWords)
        return words.enumerated().map { index, word in
            index > 0 && minorWords.contains(word) ? word : word.prefix(1).uppercased() + word.dropFirst()
        }.joined(separator: " ")
    }
}
