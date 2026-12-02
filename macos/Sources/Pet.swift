import Foundation

/// XP and levels, worked out from your stats (nothing to store but the last level seen).
enum Progression {
    static func xp(_ s: UsageStats) -> Int {
        s.prompts * 10 + s.commands * 2 + s.days.count * 25 + Achievements.unlocked.count * 50
    }

    /// Level n starts at 100·(n-1)² XP: 1 → 0, 2 → 100, 3 → 400, 5 → 1.600, 10 → 8.100...
    static func level(_ xp: Int) -> Int { Int((Double(xp) / 100).squareRoot()) + 1 }
    static func start(of level: Int) -> Int { 100 * (level - 1) * (level - 1) }

    static func title(_ level: Int) -> String {
        switch level {
        case ..<3: return L("Novato", "Rookie")
        case 3..<5: return L("Aprendiz", "Apprentice")
        case 5..<8: return L("Parceiro", "Partner")
        case 8..<12: return L("Veterano", "Veteran")
        case 12..<20: return L("Mestre", "Master")
        default: return L("Lenda", "Legend")
        }
    }

    /// How far into the current level (0...1).
    static func progress(_ xp: Int) -> Double {
        let l = level(xp)
        return Double(xp - start(of: l)) / Double(max(1, start(of: l + 1) - start(of: l)))
    }
}

/// The Tamagotchi side: your prompts feed the Claudinho; days without them make him sad.
struct PetState {
    var energy: Double      // 0...100: drains about 3 points an hour without a prompt
    var happiness: Double   // 0...100: streaks and today's prompts cheer him up

    var sad: Bool { energy < 25 }

    var label: String {
        if energy < 25 { return L("Com saudade… tô com fome de prompt 🥺", "Missing you… hungry for prompts 🥺") }
        if happiness > 75 { return L("Feliz da vida 😄", "Happy as can be 😄") }
        if energy < 50 { return L("Um pouco cansado", "A little tired") }
        return L("De boa", "Chilling")
    }

    static func from(_ s: UsageStats, now: Date = Date()) -> PetState {
        let hours = s.lastPrompt.map { now.timeIntervalSince($0) / 3600 } ?? 999
        let energy = 100 - hours * 3 + Double(min(30, s.promptsToday * 2))
        let daysAway = max(0, hours / 24 - 1)
        let happy = 30 + Double(min(40, s.streak * 8)) + Double(min(30, s.promptsToday * 3)) - daysAway * 25
        return PetState(energy: min(100, max(0, energy)), happiness: min(100, max(0, happy)))
    }
}

// MARK: - Wardrobe

enum Slot: String, CaseIterable {
    case head = "Cabeça", face = "Rosto", neck = "Pescoço"
    var name: String {
        switch self {
        case .head: return L("Cabeça", "Head")
        case .face: return L("Rosto", "Face")
        case .neck: return L("Pescoço", "Neck")
        }
    }
}

enum Accessory: String, CaseIterable, Identifiable {
    case cap, beanie, headphones, flower, sunglasses, nerdGlasses, scarf, bowtie
    var id: String { rawValue }

    var slot: Slot {
        switch self {
        case .cap, .beanie, .headphones, .flower: return .head
        case .sunglasses, .nerdGlasses: return .face
        case .scarf, .bowtie: return .neck
        }
    }

    var name: String {
        switch self {
        case .cap: return L("Boné", "Cap")
        case .beanie: return L("Gorro de lã", "Beanie")
        case .headphones: return L("Fone de ouvido", "Headphones")
        case .flower: return L("Florzinha", "Little flower")
        case .sunglasses: return L("Óculos escuros", "Sunglasses")
        case .nerdGlasses: return L("Óculos de nerd", "Nerd glasses")
        case .scarf: return L("Cachecol", "Scarf")
        case .bowtie: return L("Gravata-borboleta", "Bow tie")
        }
    }

    /// How you unlock it, and whether you have.
    var unlockHint: String {
        switch self {
        case .cap: return L("Nível 2", "Level 2")
        case .sunglasses: return L("Nível 3", "Level 3")
        case .scarf: return L("Nível 4", "Level 4")
        case .headphones: return L("Nível 5", "Level 5")
        case .flower: return L("Nível 10", "Level 10")
        case .bowtie: return L("Conquista “Papo bom”", "Achievement “Good chat”")
        case .nerdGlasses: return L("Conquista “Mão na massa”", "Achievement “Hands-on”")
        case .beanie: return L("Conquista “Esquentando”", "Achievement “Warming up”")
        }
    }

    func isUnlocked(level: Int) -> Bool {
        let u = Achievements.unlocked
        switch self {
        case .cap: return level >= 2
        case .sunglasses: return level >= 3
        case .scarf: return level >= 4
        case .headphones: return level >= 5
        case .flower: return level >= 10
        case .bowtie: return u["p100"] != nil
        case .nerdGlasses: return u["c100"] != nil
        case .beanie: return u["s3"] != nil
        }
    }
}

enum Outfit {
    static func worn(_ slot: Slot) -> Accessory? {
        UserDefaults.standard.string(forKey: "outfit.\(slot)").flatMap(Accessory.init(rawValue:))
    }
    static func wear(_ a: Accessory?, in slot: Slot) {
        UserDefaults.standard.set(a?.rawValue ?? "", forKey: "outfit.\(slot)")
    }
    static var all: [Accessory] { Slot.allCases.compactMap(worn) }
}
