import Foundation

public enum CollectionKind: String, CaseIterable, Sendable, Codable {
    case person
    case place
    case trip
    case project
    case gather
    case custom

    public var label: String {
        switch self {
        case .person: "Person"
        case .place: "Place"
        case .trip: "Trip"
        case .project: "Project"
        case .gather: "Gather"
        case .custom: "Collection"
        }
    }
}

public extension StratumCollectionRecord {
    var collectionKind: CollectionKind {
        get { CollectionKind(rawValue: collectionKindRaw) ?? .custom }
        set { collectionKindRaw = newValue.rawValue }
    }

    var displayTitle: String {
        guard let userTitle, !userTitle.isEmpty else { return Self.shownDefaultTitle(title) }
        return Self.shownPersonTitle(userTitle)
    }

    /// Unnamed groups are stored as "Person 3" or "Trip 2" in every language, which is how Sift knows they have no name yet.
    /// Only the screen translates them.
    static func shownDefaultTitle(_ title: String) -> String {
        SiftLanguage.isFrench ? replacingDefaultWord(in: title, ["Person": "Personne", "Trip": "Voyage"]) : title
    }

    /// An accepted group keeps "Person 3" as its name. Any other name was typed, and stays as typed.
    static func shownPersonTitle(_ title: String) -> String {
        SiftLanguage.isFrench ? replacingDefaultWord(in: title, ["Person": "Personne"]) : title
    }

    /// The opposite: "Personne 3", read on a French screen, is stored as "Person 3".
    static func storedPersonTitle(_ title: String) -> String {
        SiftLanguage.isFrench ? replacingDefaultWord(in: title, ["Personne": "Person"]) : title
    }

    /// Changes "Person 3", never "Person of the year".
    private static func replacingDefaultWord(in title: String, _ words: [String: String]) -> String {
        let parts = title.split(separator: " ", omittingEmptySubsequences: false)
        guard parts.count == 2, Int(parts[1]) != nil, let word = words[String(parts[0])] else { return title }
        return "\(word) \(parts[1])"
    }
}
