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
    // Keep each list short and easy to scan: the most common words a parent
    // types in a Calendar event, at most 2 words each. A 2-word keyword wins
    // over a 1-word one, and a specific word wins over a general one (see
    // `generalKeywords`), so "Soccer practice" and "Art class" already get the right icon.
    static let all: [AutoIconCategory] = [
        AutoIconCategory(name: "Sport", color: Palette.green, matches: [
            AutoIconMatch(symbol: "figure.run", keywords: [
                "sport", "sports", "practice", "training", "game", "match", "team",
                "running", "jogging", "track", "race", "athletics", "entrainement"
            ]),
            AutoIconMatch(symbol: "soccerball", keywords: [
                "soccer", "futsal"
            ]),
            AutoIconMatch(symbol: "basketball", keywords: [
                "basketball", "basket"
            ]),
            AutoIconMatch(symbol: "tennisball", keywords: ["tennis", "badminton", "ping pong"]),
            AutoIconMatch(symbol: "baseball", keywords: ["baseball", "softball", "t-ball", "little league"]),
            AutoIconMatch(symbol: "football", keywords: ["football", "rugby"]),
            AutoIconMatch(symbol: "volleyball", keywords: ["volleyball", "volley"]),
            AutoIconMatch(symbol: "figure.hockey", keywords: ["hockey", "ringette"]),
            AutoIconMatch(symbol: "figure.pool.swim", keywords: [
                "swim", "swimming",
                "swimming pool", "pool", "natation", "piscine"
            ]),
            AutoIconMatch(symbol: "figure.skating", keywords: [
                "skating", "ice skating", "skate", "figure skating", "patin", "patinage"
            ]),
            AutoIconMatch(symbol: "figure.skiing.downhill", keywords: ["ski", "skiing", "snowboard"]),
            AutoIconMatch(symbol: "figure.gymnastics", keywords: [
                "gym", "gymnastics", "gymnastique", "trampoline", "tumbling", "cheer"
            ]),
            AutoIconMatch(symbol: "figure.martial.arts", keywords: [
                "karate", "judo", "taekwondo", "jiu jitsu", "kung fu", "martial arts", "arts martiaux"
            ]),
            AutoIconMatch(symbol: "figure.dance", keywords: [
                "dance", "dancing", "ballet", "hip hop", "danse"
            ]),
            AutoIconMatch(symbol: "figure.yoga", keywords: ["yoga", "stretching"]),
            AutoIconMatch(symbol: "figure.climbing", keywords: ["climbing", "rock climbing", "bouldering", "escalade"]),
            AutoIconMatch(symbol: "bicycle", keywords: ["bike", "bike ride", "bicycle", "cycling", "velo"]),
            AutoIconMatch(symbol: "figure.hiking", keywords: ["hike", "hiking", "scouts", "girl guides"]),
            AutoIconMatch(symbol: "figure.equestrian.sports", keywords: [
                "horse", "horseback riding", "riding lesson", "equitation", "pony"
            ]),
            AutoIconMatch(symbol: "figure.bowling", keywords: ["bowling", "quilles"]),
            AutoIconMatch(symbol: "figure.golf", keywords: ["golf", "mini golf"]),
            AutoIconMatch(symbol: "figure.fishing", keywords: ["fishing", "peche"]),
            AutoIconMatch(symbol: "trophy", keywords: [
                "tournament", "tournoi", "championship", "competition", "playoffs"
            ])
        ]),
        AutoIconCategory(name: "School", color: Palette.cyan, matches: [
            AutoIconMatch(symbol: "graduationcap", keywords: [
                "school", "class", "lesson", "classe", "cours", "ecole",
                "kindergarten", "preschool", "maternelle", "college", "university", "lecon"
            ]),
            AutoIconMatch(symbol: "pencil.and.ruler", keywords: ["math", "maths", "mathematiques"]),
            AutoIconMatch(symbol: "studentdesk", keywords: ["exam", "test", "quiz", "examen", "spelling test"]),
            AutoIconMatch(symbol: "building.columns", keywords: [
                "museum", "field trip", "school trip", "musee", "sortie scolaire"
            ]),
            AutoIconMatch(symbol: "backpack", keywords: ["school supplies", "first day", "rentree"]),
            AutoIconMatch(symbol: "flask", keywords: ["science", "experiment", "lab"]),
            AutoIconMatch(symbol: "figure.2.and.child.holdinghands", keywords: [
                "daycare", "after school", "before school", "after-school", "garderie"
            ]),
            AutoIconMatch(symbol: "figure.play", keywords: ["recess", "playground", "play time", "recreation"])
        ]),
        AutoIconCategory(name: "Homework", color: Palette.purple, matches: [
            AutoIconMatch(symbol: "book", keywords: [
                "homework", "study", "studying", "reading", "read aloud", "book report",
                "devoir", "etude", "lire"
            ]),
            AutoIconMatch(symbol: "books.vertical", keywords: ["library", "story time", "bibliotheque"]),
            AutoIconMatch(symbol: "pencil", keywords: [
                "writing", "spelling", "handwriting", "journal", "ecriture", "dictee"
            ]),
            AutoIconMatch(symbol: "laptopcomputer", keywords: [
                "computer", "coding", "online class", "zoom class", "ordinateur", "programmation"
            ])
        ]),
        AutoIconCategory(name: "Doctor", color: Palette.magenta, matches: [
            AutoIconMatch(symbol: "cross.case", keywords: [
                "doctor", "dr", "clinic", "hospital", "checkup", "check up", "pediatrician",
                "physio", "physiotherapy", "occupational therapy",
                "docteur", "medecin", "clinique", "hopital", "ergo"
            ]),
            AutoIconMatch(symbol: "mouth", keywords: [
                "dentist", "orthodontist", "teeth cleaning", "braces", "dentiste", "orthodontiste"
            ]),
            AutoIconMatch(symbol: "eye", keywords: [
                "optometrist", "eye doctor", "eye exam", "glasses", "ophthalmologist", "optometriste"
            ]),
            AutoIconMatch(symbol: "ear", keywords: ["hearing", "hearing test", "audiologist", "audiologiste"]),
            AutoIconMatch(symbol: "stethoscope", keywords: ["nurse", "school nurse", "infirmiere"]),
            AutoIconMatch(symbol: "brain.head.profile", keywords: [
                "therapy", "therapist", "psychologist", "counselor", "counseling", "aba",
                "therapie", "psychologue"
            ]),
            AutoIconMatch(symbol: "bubble.left.and.bubble.right", keywords: [
                "speech", "speech therapy", "speech therapist", "orthophonie", "orthophoniste"
            ])
        ]),
        AutoIconCategory(name: "Medicine", color: Palette.magenta, matches: [
            AutoIconMatch(symbol: "pills", keywords: [
                "medicine", "medication", "meds", "pill", "vitamin", "inhaler", "medicament"
            ]),
            AutoIconMatch(symbol: "syringe", keywords: [
                "vaccine", "vaccination", "flu shot", "booster", "blood test", "injection",
                "vaccin"
            ]),
            AutoIconMatch(symbol: "bandage", keywords: ["bandage", "band-aid", "stitches", "pansement"])
        ]),
        AutoIconCategory(name: "Food", color: Palette.orange, matches: [
            AutoIconMatch(symbol: "fork.knife", keywords: [
                "lunch", "dinner", "supper", "meal", "restaurant",
                "diner", "souper", "repas", "manger"
            ]),
            AutoIconMatch(symbol: "cup.and.saucer", keywords: ["breakfast", "brunch", "dejeuner", "petit dejeuner"]),
            AutoIconMatch(symbol: "carrot", keywords: ["snack", "collation", "gouter"]),
            AutoIconMatch(symbol: "birthday.cake", keywords: [
                "birthday", "bday", "anniversaire"
            ]),
            AutoIconMatch(symbol: "frying.pan", keywords: [
                "cooking", "cook", "baking", "cuisine"
            ])
        ]),
        AutoIconCategory(name: "Fun", color: Palette.yellow, matches: [
            AutoIconMatch(symbol: "party.popper", keywords: ["party", "celebration", "halloween", "fete"]),
            AutoIconMatch(symbol: "popcorn", keywords: ["movie", "movies", "cinema", "film"]),
            AutoIconMatch(symbol: "gamecontroller", keywords: [
                "video game", "gaming", "nintendo", "minecraft", "jeu video"
            ]),
            AutoIconMatch(symbol: "puzzlepiece", keywords: [
                "puzzle", "board game", "game night", "lego", "jeux societe"
            ]),
            AutoIconMatch(symbol: "teddybear", keywords: ["toys", "pretend play", "jouets"]),
            AutoIconMatch(symbol: "tv", keywords: ["tv", "screen time", "cartoons", "television", "tele"]),
            AutoIconMatch(symbol: "paintpalette", keywords: [
                "art", "painting", "drawing", "crafts", "craft", "coloring",
                "peinture", "dessin", "bricolage"
            ]),
            AutoIconMatch(symbol: "theatermasks", keywords: [
                "theater", "theatre", "drama", "play rehearsal", "spectacle"
            ]),
            AutoIconMatch(symbol: "tree", keywords: ["park", "nature walk", "forest", "parc", "foret"]),
            AutoIconMatch(symbol: "beach.umbrella", keywords: ["beach", "splash pad", "water park", "plage"]),
            AutoIconMatch(symbol: "tent", keywords: ["camp", "camping"]),
            AutoIconMatch(symbol: "pawprint", keywords: [
                "vet", "veterinarian", "dog", "cat", "pet", "zoo", "farm", "aquarium",
                "veterinaire", "chien", "ferme"
            ]),
            AutoIconMatch(symbol: "person.2", keywords: [
                "playdate", "play date", "friend", "friends", "sleepover", "ami", "amie"
            ]),
            AutoIconMatch(symbol: "leaf", keywords: ["garden", "gardening", "plants", "jardin"]),
            AutoIconMatch(symbol: "snowflake", keywords: ["snow", "sledding", "snowman", "glissade"])
        ]),
        AutoIconCategory(name: "Music", color: Palette.purple, matches: [
            AutoIconMatch(symbol: "music.note", keywords: [
                "music", "band", "orchestra", "concert", "recital",
                "violin", "drums", "flute", "musique", "violon"
            ]),
            AutoIconMatch(symbol: "pianokeys", keywords: [
                "piano", "keyboard", "clavier"
            ]),
            AutoIconMatch(symbol: "guitars", keywords: ["guitar", "ukulele", "guitare"]),
            AutoIconMatch(symbol: "music.mic", keywords: [
                "singing", "sing", "choir", "voice lesson", "karaoke", "chorale", "chanter"
            ])
        ]),
        AutoIconCategory(name: "Transport", color: Palette.yellow, matches: [
            AutoIconMatch(symbol: "bus", keywords: ["bus", "autobus"]),
            AutoIconMatch(symbol: "car", keywords: [
                "car", "drive", "pickup", "pick up", "drop off", "drop-off",
                "carpool", "voiture"
            ]),
            AutoIconMatch(symbol: "airplane", keywords: ["flight", "plane", "airport", "trip", "avion", "aeroport"]),
            AutoIconMatch(symbol: "train.side.front.car", keywords: ["train"]),
            AutoIconMatch(symbol: "tram", keywords: ["metro", "subway", "tramway"]),
            AutoIconMatch(symbol: "sailboat", keywords: ["boat", "ferry", "bateau", "traversier"]),
            AutoIconMatch(symbol: "scooter", keywords: ["scooter", "trottinette"]),
            AutoIconMatch(symbol: "figure.walk", keywords: ["walk", "walking", "marche", "promenade"])
        ]),
        AutoIconCategory(name: "Home", color: Palette.red, matches: [
            AutoIconMatch(symbol: "house", keywords: ["home", "house", "maison"]),
            AutoIconMatch(symbol: "bed.double", keywords: [
                "bed", "bedtime", "sleep", "nap", "quiet time", "sieste", "dodo", "coucher"
            ]),
            AutoIconMatch(symbol: "alarm", keywords: ["wake up", "morning routine", "reveil"]),
            AutoIconMatch(symbol: "shower", keywords: ["shower", "brush teeth", "douche"]),
            AutoIconMatch(symbol: "bathtub", keywords: ["bath", "bain"]),
            AutoIconMatch(symbol: "toilet", keywords: ["toilet", "potty", "bathroom", "toilette"]),
            AutoIconMatch(symbol: "tshirt", keywords: [
                "get dressed", "pajamas", "clothes", "uniform", "habiller", "vetements"
            ]),
            AutoIconMatch(symbol: "bubbles.and.sparkles", keywords: [
                "cleaning", "clean up", "tidy up", "chores", "laundry", "menage", "ranger"
            ]),
            AutoIconMatch(symbol: "headphones", keywords: ["calm down", "sensory break", "relax", "pause"]),
            AutoIconMatch(symbol: "figure.and.child.holdinghands", keywords: [
                "family", "grandma", "grandpa", "grandparents", "mom", "dad", "babysitter",
                "famille", "grand-maman", "grand-papa", "mamie", "papi", "maman", "papa", "gardienne"
            ]),
            AutoIconMatch(symbol: "video", keywords: ["facetime", "video call", "phone call", "appel video"])
        ]),
        // Events named after someone ("Mr. Ali", "Mme Tremblay") or meeting them.
        AutoIconCategory(name: "People", color: Palette.cyan, matches: [
            AutoIconMatch(symbol: "person.fill", keywords: [
                "mr", "mrs", "ms", "teacher", "coach", "tutor", "tutoring", "educator",
                "monsieur", "madame", "mme", "prof", "enseignant", "enseignante", "tuteur"
            ]),
            AutoIconMatch(symbol: "briefcase", keywords: [
                "office", "work", "meeting", "conference", "parent teacher", "parent-teacher", "bureau", "travail", "reunion"
            ]),
            AutoIconMatch(symbol: "calendar.badge.clock", keywords: [
                "appointment", "appt", "rendez-vous", "rdv"
            ])
        ]),
        AutoIconCategory(name: "Errands", color: Palette.red, matches: [
            AutoIconMatch(symbol: "cart", keywords: [
                "groceries", "grocery", "supermarket", "costco", "epicerie"
            ]),
            AutoIconMatch(symbol: "bag", keywords: ["shopping", "mall", "magasin"]),
            AutoIconMatch(symbol: "scissors", keywords: [
                "haircut", "hairdresser", "barber", "hair salon", "coiffeur", "coiffeuse"
            ]),
            AutoIconMatch(symbol: "gift", keywords: ["gift", "christmas", "presents", "cadeau", "noel"])
        ])
    ]

    /// The closest icon for an event, or `nil` when none of the words is in it.
    ///
    /// The title counts before the place, and the place before the parents' notes.
    /// Within the same text, see `bestMatch(in:)`.
    static func icon(forLabel label: String, location: String?, notes: String?) -> IconSource? {
        for text in [label, location, notes].compactMap({ $0 }) {
            if let match = bestMatch(in: text) {
                return .symbol(name: match.symbol, colorHex: match.colorHex)
            }
        }
        return nil
    }

    /// Words that often come with a more specific one ("Soccer practice", "Art class",
    /// "Dentist appointment"). They only count when nothing more specific is in the text.
    static let generalKeywords: Set<String> = [
        "sport", "sports", "practice", "training", "entrainement", "game", "match", "team",
        "class", "classe", "lesson", "lecon", "cours", "school", "ecole",
        "appointment", "appt", "rendez-vous", "rdv", "meeting", "reunion",
        "party", "fete", "celebration", "camp", "trip"
    ]

    /// The category and symbol that best fit one piece of text. Among the keywords
    /// found: a specific word beats a general one, then more words beat fewer
    /// ("speech therapy" beats "therapy"), then the longer word wins. On a full
    /// tie, the earlier entry of the list wins.
    static func bestMatch(in text: String) -> (category: AutoIconCategory, symbol: String, colorHex: String)? {
        let normalized = normalize(text)
        guard !normalized.isEmpty else { return nil }

        var best: (category: AutoIconCategory, symbol: String, score: [Int])?
        for category in all {
            for match in category.matches {
                for keyword in match.keywords where contains(normalized, keyword: keyword) {
                    let score = [
                        generalKeywords.contains(keyword) ? 0 : 1,
                        keyword.split(separator: " ").count,
                        keyword.count
                    ]
                    // Strictly better only, so on a tie the earlier entry stays.
                    if best.map({ $0.score.lexicographicallyPrecedes(score) }) ?? true {
                        best = (category, match.symbol, score)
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
    /// Also used for the parents' own rules. `normalizedText` must come from `normalize(_:)`.
    static func contains(_ normalizedText: String, keyword: String) -> Bool {
        let word = normalize(keyword).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty else { return false }
        let escaped = NSRegularExpression.escapedPattern(for: word)
        let pattern = "(?<![\\p{L}\\p{N}])\(escaped)(s|es|x)?(?![\\p{L}\\p{N}])"
        return normalizedText.range(of: pattern, options: .regularExpression) != nil
    }
}
