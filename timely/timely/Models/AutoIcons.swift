//
//  AutoIcons.swift
//  timely
//
//  Built-in list of things an event can be about, each with the SF Symbol
//  closest to it. When an event has no icon and no parents' rule matches,
//  the app picks the most specific symbol whose word is in the event:
//  "Piano lesson" gets the piano keys, "Swimming" the swimmer, "Dentist" the mouth.
//
//  Words are in English and French. Matching ignores case and accents,
//  and accepts plurals ("games", "devoirs", "jeux").
//

import Foundation

/// One SF Symbol and the words that pick it.
struct AutoIconMatch: Hashable {
    let symbol: String
    let keywords: [String]
}

/// A family of symbols sharing one palette color, e.g. Sport.
struct AutoIconCategory: Identifiable, Hashable {
    let name: String
    let color: PaletteColor
    /// The first entry is the general symbol of the category; the others are more specific.
    let matches: [AutoIconMatch]

    var id: String { name }
    var symbol: String { matches.first?.symbol ?? "questionmark" }
    var allKeywords: [String] { matches.flatMap(\.keywords) }
}

enum AutoIcons {
    static let all: [AutoIconCategory] = [
        AutoIconCategory(name: "Sport", color: Palette.green, matches: [
            AutoIconMatch(symbol: "figure.run", keywords: [
                "sport", "practice", "training", "entrainement", "match", "game", "team", "equipe",
                "run", "running", "jogging", "athletics", "athletisme"
            ]),
            AutoIconMatch(symbol: "soccerball", keywords: ["soccer", "foot", "futsal"]),
            AutoIconMatch(symbol: "basketball", keywords: ["basketball", "basket"]),
            AutoIconMatch(symbol: "tennisball", keywords: ["tennis"]),
            AutoIconMatch(symbol: "baseball", keywords: ["baseball", "softball"]),
            AutoIconMatch(symbol: "football", keywords: ["football", "rugby"]),
            AutoIconMatch(symbol: "volleyball", keywords: ["volleyball", "volley"]),
            AutoIconMatch(symbol: "figure.hockey", keywords: ["hockey", "ringuette", "ringette"]),
            AutoIconMatch(symbol: "figure.pool.swim", keywords: [
                "swim", "swimming", "pool", "natation", "piscine", "nage"
            ]),
            AutoIconMatch(symbol: "figure.skating", keywords: ["skating", "skate", "patin", "patinage"]),
            AutoIconMatch(symbol: "figure.skiing.downhill", keywords: ["ski", "skiing"]),
            AutoIconMatch(symbol: "figure.gymnastics", keywords: ["gym", "gymnastics", "gymnastique"]),
            AutoIconMatch(symbol: "figure.martial.arts", keywords: [
                "karate", "judo", "taekwondo", "martial arts", "arts martiaux"
            ]),
            AutoIconMatch(symbol: "figure.dance", keywords: ["dance", "dancing", "danse", "ballet"]),
            AutoIconMatch(symbol: "figure.yoga", keywords: ["yoga"]),
            AutoIconMatch(symbol: "figure.climbing", keywords: ["climbing", "escalade"]),
            AutoIconMatch(symbol: "bicycle", keywords: ["bike", "bicycle", "cycling", "velo"]),
            AutoIconMatch(symbol: "trophy", keywords: ["tournament", "tournoi", "championship", "competition"])
        ]),
        AutoIconCategory(name: "School", color: Palette.cyan, matches: [
            AutoIconMatch(symbol: "graduationcap", keywords: [
                "school", "class", "classe", "cours", "ecole", "lesson", "lecon",
                "college", "university", "universite", "kindergarten", "maternelle"
            ]),
            AutoIconMatch(symbol: "pencil.and.ruler", keywords: ["math", "maths", "mathematiques"]),
            AutoIconMatch(symbol: "studentdesk", keywords: ["exam", "examen", "test", "quiz"]),
            AutoIconMatch(symbol: "building.columns", keywords: [
                "museum", "musee", "field trip", "sortie scolaire"
            ]),
            AutoIconMatch(symbol: "backpack", keywords: ["back to school", "rentree"])
        ]),
        AutoIconCategory(name: "Homework", color: Palette.purple, matches: [
            AutoIconMatch(symbol: "book", keywords: [
                "homework", "devoir", "study", "etude", "reading", "lecture", "read", "lire"
            ]),
            AutoIconMatch(symbol: "books.vertical", keywords: ["library", "bibliotheque"]),
            AutoIconMatch(symbol: "pencil", keywords: ["writing", "ecriture", "spelling", "dictee"]),
            AutoIconMatch(symbol: "laptopcomputer", keywords: [
                "computer", "ordinateur", "coding", "programmation"
            ])
        ]),
        AutoIconCategory(name: "Doctor", color: Palette.magenta, matches: [
            AutoIconMatch(symbol: "cross.case", keywords: [
                "doctor", "docteur", "dr", "medecin", "clinic", "clinique", "hospital", "hopital",
                "checkup", "pediatrician", "pediatre", "physio", "physiotherapy", "physiotherapie",
                "occupational therapy", "ergotherapie", "ergo"
            ]),
            AutoIconMatch(symbol: "mouth", keywords: [
                "dentist", "dentiste", "orthodontist", "orthodontiste", "teeth", "dents"
            ]),
            AutoIconMatch(symbol: "eye", keywords: [
                "optometrist", "optometriste", "eye exam", "ophthalmologist", "ophtalmologiste"
            ]),
            AutoIconMatch(symbol: "ear", keywords: ["hearing", "audiologist", "audiologiste"]),
            AutoIconMatch(symbol: "stethoscope", keywords: ["nurse", "infirmiere"]),
            AutoIconMatch(symbol: "brain.head.profile", keywords: [
                "psychologist", "psychologue", "therapy", "therapie", "therapist", "therapeute"
            ]),
            AutoIconMatch(symbol: "bubble.left.and.bubble.right", keywords: [
                "speech", "speech therapy", "orthophonie", "orthophoniste"
            ])
        ]),
        AutoIconCategory(name: "Medicine", color: Palette.magenta, matches: [
            AutoIconMatch(symbol: "pills", keywords: [
                "medicine", "medication", "medicament", "pill", "vitamin", "vitamine"
            ]),
            AutoIconMatch(symbol: "syringe", keywords: [
                "vaccine", "vaccin", "shot", "injection", "blood test", "prise de sang"
            ]),
            AutoIconMatch(symbol: "bandage", keywords: ["bandage", "pansement"])
        ]),
        AutoIconCategory(name: "Food", color: Palette.orange, matches: [
            AutoIconMatch(symbol: "fork.knife", keywords: [
                "lunch", "dinner", "supper", "diner", "souper", "meal", "repas",
                "restaurant", "eat", "manger"
            ]),
            AutoIconMatch(symbol: "cup.and.saucer", keywords: ["breakfast", "dejeuner", "petit dejeuner"]),
            AutoIconMatch(symbol: "carrot", keywords: ["snack", "collation", "gouter"]),
            AutoIconMatch(symbol: "birthday.cake", keywords: ["birthday", "anniversaire"]),
            AutoIconMatch(symbol: "frying.pan", keywords: ["cooking", "cook", "cuisine", "baking"])
        ]),
        AutoIconCategory(name: "Fun", color: Palette.yellow, matches: [
            AutoIconMatch(symbol: "party.popper", keywords: ["party", "fete", "celebration"]),
            AutoIconMatch(symbol: "popcorn", keywords: ["movie", "cinema", "film"]),
            AutoIconMatch(symbol: "gamecontroller", keywords: ["video game", "jeu video", "jeux video"]),
            AutoIconMatch(symbol: "puzzlepiece", keywords: ["puzzle", "casse-tete", "board game", "jeu de societe"]),
            AutoIconMatch(symbol: "paintpalette", keywords: [
                "art", "painting", "peinture", "drawing", "dessin", "craft", "bricolage"
            ]),
            AutoIconMatch(symbol: "theatermasks", keywords: ["theater", "theatre", "show", "spectacle"]),
            AutoIconMatch(symbol: "tree", keywords: ["park", "parc", "playground", "forest", "foret"]),
            AutoIconMatch(symbol: "beach.umbrella", keywords: ["beach", "plage"]),
            AutoIconMatch(symbol: "tent", keywords: ["camp", "camping"]),
            AutoIconMatch(symbol: "pawprint", keywords: [
                "vet", "veterinarian", "veterinaire", "dog", "chien", "zoo", "farm", "ferme"
            ]),
            AutoIconMatch(symbol: "person.2", keywords: ["playdate", "friend", "ami", "amie", "sleepover"])
        ]),
        AutoIconCategory(name: "Music", color: Palette.purple, matches: [
            AutoIconMatch(symbol: "music.note", keywords: [
                "music", "musique", "choir", "chorale", "concert", "violin", "violon", "drums", "batterie"
            ]),
            AutoIconMatch(symbol: "pianokeys", keywords: ["piano", "keyboard", "clavier"]),
            AutoIconMatch(symbol: "guitars", keywords: ["guitar", "guitare", "ukulele"]),
            AutoIconMatch(symbol: "music.mic", keywords: ["singing", "sing", "chant", "chanter", "karaoke"])
        ]),
        AutoIconCategory(name: "Transport", color: Palette.yellow, matches: [
            AutoIconMatch(symbol: "bus", keywords: ["bus", "autobus", "school bus"]),
            AutoIconMatch(symbol: "car", keywords: [
                "car", "drive", "ride", "pickup", "pick up", "drop off", "carpool", "voiture", "auto"
            ]),
            AutoIconMatch(symbol: "airplane", keywords: ["flight", "plane", "airport", "avion", "aeroport"]),
            AutoIconMatch(symbol: "train.side.front.car", keywords: ["train"]),
            AutoIconMatch(symbol: "tram", keywords: ["metro", "subway", "tramway"]),
            AutoIconMatch(symbol: "sailboat", keywords: ["boat", "bateau", "ferry", "traversier"]),
            AutoIconMatch(symbol: "figure.walk", keywords: ["walk", "marche", "promenade"])
        ]),
        AutoIconCategory(name: "Home", color: Palette.red, matches: [
            AutoIconMatch(symbol: "house", keywords: ["home", "house", "maison"]),
            AutoIconMatch(symbol: "bed.double", keywords: [
                "bed", "bedtime", "sleep", "nap", "sieste", "dodo", "coucher"
            ]),
            AutoIconMatch(symbol: "shower", keywords: ["shower", "douche"]),
            AutoIconMatch(symbol: "bathtub", keywords: ["bath", "bain"]),
            AutoIconMatch(symbol: "tshirt", keywords: ["get dressed", "habiller", "clothes", "vetements"]),
            AutoIconMatch(symbol: "bubbles.and.sparkles", keywords: [
                "cleaning", "clean up", "tidy", "chores", "menage", "ranger"
            ]),
            AutoIconMatch(symbol: "figure.and.child.holdinghands", keywords: [
                "family", "famille", "grandma", "grandpa", "grandmother", "grandfather",
                "grand-maman", "grand-papa", "grand-mere", "grand-pere", "mamie", "papi",
                "mom", "dad", "maman", "papa", "babysitter", "gardienne"
            ]),
            AutoIconMatch(symbol: "video", keywords: ["facetime", "video call", "appel video", "call", "appel"])
        ]),
        // Events named after someone ("Mr. Ali", "Mme Tremblay") or meeting them.
        AutoIconCategory(name: "People", color: Palette.cyan, matches: [
            AutoIconMatch(symbol: "person.fill", keywords: [
                "mr", "mrs", "ms", "miss", "mister", "sir", "madam",
                "monsieur", "madame", "mme", "mlle", "mademoiselle",
                "teacher", "prof", "professeur", "enseignant", "enseignante",
                "coach", "tutor", "tuteur", "tutrice", "educator", "educatrice", "educateur"
            ]),
            AutoIconMatch(symbol: "briefcase", keywords: [
                "office", "bureau", "work", "travail", "meeting", "reunion"
            ]),
            AutoIconMatch(symbol: "calendar.badge.clock", keywords: [
                "appointment", "rendez-vous", "rdv"
            ])
        ]),
        AutoIconCategory(name: "Errands", color: Palette.red, matches: [
            AutoIconMatch(symbol: "cart", keywords: ["groceries", "grocery", "epicerie", "supermarket"]),
            AutoIconMatch(symbol: "bag", keywords: ["shopping", "mall", "magasin", "store"]),
            AutoIconMatch(symbol: "scissors", keywords: ["haircut", "hairdresser", "barber", "coiffeur", "coiffeuse"]),
            AutoIconMatch(symbol: "gift", keywords: ["gift", "present", "cadeau"])
        ])
    ]

    /// The closest icon for an event, or `nil` when none of the words is in it.
    ///
    /// The title counts before the place, and the place before the parents' notes.
    /// Within the same text, the longest word wins, so "speech therapy" beats
    /// "therapy" and "video game" beats "game".
    static func icon(forLabel label: String, location: String?, notes: String?) -> IconSource? {
        for text in [label, location, notes].compactMap({ $0 }) {
            if let match = bestMatch(in: text) {
                return .symbol(name: match.symbol, colorHex: match.colorHex)
            }
        }
        return nil
    }

    /// The category and symbol that best fit one piece of text.
    static func bestMatch(in text: String) -> (category: AutoIconCategory, symbol: String, colorHex: String)? {
        let normalized = normalize(text)
        guard !normalized.isEmpty else { return nil }

        var best: (category: AutoIconCategory, symbol: String, length: Int)?
        for category in all {
            for match in category.matches {
                for keyword in match.keywords where contains(normalized, keyword: keyword) {
                    // Strictly longer only: on a tie the earlier entry of the list wins.
                    if keyword.count > (best?.length ?? 0) {
                        best = (category, match.symbol, keyword.count)
                    }
                }
            }
        }
        return best.map { ($0.category, $0.symbol, $0.category.color.hex) }
    }

    /// The category a symbol of this list belongs to.
    static func category(forSymbol symbol: String) -> AutoIconCategory? {
        all.first { category in category.matches.contains { $0.symbol == symbol } }
    }

    // MARK: Matching

    /// Lowercase, no accents, so "École" and "ecole" are the same word.
    static func normalize(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    /// The keyword is a whole word (or words) of the text, plurals allowed:
    /// "game" matches "Games" but not "Gamer"; "art" doesn't match "party".
    private static func contains(_ normalizedText: String, keyword: String) -> Bool {
        let escaped = NSRegularExpression.escapedPattern(for: normalize(keyword))
        let pattern = "(?<![\\p{L}\\p{N}])\(escaped)(s|es|x)?(?![\\p{L}\\p{N}])"
        return normalizedText.range(of: pattern, options: .regularExpression) != nil
    }
}
