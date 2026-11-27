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
        case ..<3: return "Novato"
        case 3..<5: return "Aprendiz"
        case 5..<8: return "Parceiro"
        case 8..<12: return "Veterano"
        case 12..<20: return "Mestre"
        default: return "Lenda"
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
        if energy < 25 { return "Com saudade… tô com fome de prompt 🥺" }
        if happiness > 75 { return "Feliz da vida 😄" }
        if energy < 50 { return "Um pouco cansado" }
        return "De boa"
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

enum Slot: String, CaseIterable { case head = "Cabeça", face = "Rosto", neck = "Pescoço" }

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
        case .cap: return "Boné"
        case .beanie: return "Gorro de lã"
        case .headphones: return "Fone de ouvido"
        case .flower: return "Florzinha"
        case .sunglasses: return "Óculos escuros"
        case .nerdGlasses: return "Óculos de nerd"
        case .scarf: return "Cachecol"
        case .bowtie: return "Gravata-borboleta"
        }
    }

    /// How you unlock it, and whether you have.
    var unlockHint: String {
        switch self {
        case .cap: return "Nível 2"
        case .sunglasses: return "Nível 3"
        case .scarf: return "Nível 4"
        case .headphones: return "Nível 5"
        case .flower: return "Nível 10"
        case .bowtie: return "Conquista “Papo bom”"
        case .nerdGlasses: return "Conquista “Mão na massa”"
        case .beanie: return "Conquista “Esquentando”"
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
