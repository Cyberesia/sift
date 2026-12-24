import Foundation

/// Local stand-in for Refgarden's style checkboxes.
/// Filters the library by words already on the asset (name, labels). No network.
public enum VisualDirection: String, CaseIterable, Identifiable, Sendable {
    case cinematic
    case typography
    case chrome
    case botanical
    case analog
    case minimal
    case surreal
    case scientific
    case screens
    case people
    case outdoors
    case places
    case food
    case animals
    case devices
    case night
    case video

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .cinematic: tr("Cinematic", "Cinéma")
        case .typography: tr("Typography", "Typographie")
        case .chrome: tr("Chrome", "Chrome")
        case .botanical: tr("Botanical", "Botanique")
        case .analog: tr("Analog", "Argentique")
        case .minimal: tr("Minimal", "Minimal")
        case .surreal: tr("Surreal", "Surréel")
        case .scientific: tr("Scientific", "Scientifique")
        case .screens: tr("Screens", "Écrans")
        case .people: tr("People", "Personnes")
        case .outdoors: tr("Outdoors", "Dehors")
        case .places: tr("Places", "Lieux")
        case .food: tr("Food", "À table")
        case .animals: tr("Animals", "Animaux")
        case .devices: tr("Devices", "Appareils")
        case .night: tr("Night", "Nuit")
        case .video: tr("Video", "Vidéo")
        }
    }

    public var detail: String {
        switch self {
        case .cinematic: tr("Atmospheric photography, dramatic light and wide compositions", "Photos d’ambiance, lumière forte et plans larges")
        case .typography: tr("Posters, expressive lettering and editorial graphics", "Affiches, lettrages et graphisme éditorial")
        case .chrome: tr("Reflective metal, silver objects and polished surfaces", "Métal, objets argentés et surfaces polies")
        case .botanical: tr("Plants, organic forms and botanical studies", "Plantes, formes organiques et planches botaniques")
        case .analog: tr("Film photography, grain, archival paper and tactile print", "Photo argentique, grain et tirages papier")
        case .minimal: tr("Simple shapes, restrained color and negative space", "Formes simples, peu de couleurs et beaucoup de vide")
        case .surreal: tr("Unexpected scale, dreamlike forms and strange juxtapositions", "Échelles inattendues, formes de rêve et rapprochements étranges")
        case .scientific: tr("Diagrams, specimens, technical drawings and instrument imagery", "Schémas, spécimens, dessins techniques et images d’instruments")
        case .screens: tr("Screenshots, interfaces, and documents captured from a screen", "Captures, interfaces et documents pris à l’écran")
        case .people: tr("Faces, portraits, adults, and children", "Visages, portraits, adultes et enfants")
        case .outdoors: tr("Sky, landscape, grass, and outdoor scenes", "Ciel, paysages, herbe et scènes d’extérieur")
        case .places: tr("Rooms, streets, buildings, and architecture", "Pièces, rues, bâtiments et architecture")
        case .food: tr("Meals, drinks, and table settings", "Repas, boissons et tables dressées")
        case .animals: tr("Cats, dogs, birds, and other animals", "Chats, chiens, oiseaux et autres animaux")
        case .devices: tr("Computers, phones, and other machines", "Ordinateurs, téléphones et autres machines")
        case .night: tr("Night, neon, and low light", "Nuit, néons et faible lumière")
        case .video: tr("Video files in the catalog", "Les vidéos du catalogue")
        }
    }

    var keywords: [String] {
        switch self {
        case .cinematic: ["cinematic", "dramatic", "sunset", "portrait", "landscape", "sky"]
        case .typography: ["poster", "letter", "sign", "typography", "writing", "printed_page"]
        case .chrome: ["metal", "silver", "chrome", "car", "steel", "reflection"]
        case .botanical: ["plant", "flower", "leaf", "tree", "garden", "botanical", "fern", "grass"]
        case .analog: ["film", "grain", "vintage", "analog", "polaroid"]
        case .minimal: ["minimal", "geometric", "abstract"]
        case .surreal: ["surreal", "dream", "nebula", "collage"]
        case .scientific: ["diagram", "map", "chart", "microscope", "specimen", "instrument"]
        case .screens: ["screenshot", "screen", "interface", "computer"]
        case .people: ["people", "person", "adult", "child", "face", "portrait"]
        case .outdoors: ["outdoor", "landscape", "sky", "grass", "nature", "mountain", "beach"]
        case .places: ["building", "structure", "indoor", "room", "street", "city", "architecture"]
        case .food: ["food", "drink", "tableware", "meal", "fruit", "utensil"]
        case .animals: ["animal", "cat", "dog", "bird", "feline", "mammal", "pet"]
        case .devices: ["computer", "phone", "machine", "electronics", "consumer_electronics", "device"]
        case .night: ["night", "neon", "dark"]
        case .video: []
        }
    }
}

public enum VisualDirectionFilter {
    public static func matches(
        fileName: String,
        categories: [String],
        personName: String?,
        directions: Set<VisualDirection>,
        animals: [String] = [],
        faceCount: Int = 0,
        kind: MediaKind? = nil
    ) -> Bool {
        guard !directions.isEmpty else { return true }
        let haystack = ([fileName, personName ?? ""] + categories + animals)
            .joined(separator: " ")
        return directions.contains { direction in
            if direction == .video { return kind == .video }
            if direction == .people, faceCount > 0 { return true }
            return direction.keywords.contains { SearchTermMatcher.containsTerm($0, in: haystack) }
        }
    }
}
