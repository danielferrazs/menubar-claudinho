import Cocoa
import SwiftUI

/// Every animation the mascot has, for the "Animações" (Animations) gallery in the app window.
struct AnimationItem: Identifiable {
    let id: String
    let group: String
    let title: String
    let detail: String
    let loop: Double                 // seconds before the preview starts over
    let make: (Double) -> Scene      // the scene at time t (0 ... loop)
}

enum AnimationCatalog {
    static var groups: [String] { [L("Estados", "States"), L("Danças", "Dances"), L("Momentos", "Moments"), L("Fantasias", "Costumes")] }

    /// Built on demand so the texts follow the app language.
    static var all: [AnimationItem] {
        var a: [AnimationItem] = []
        let g = groups
        func add(_ id: String, _ g: String, _ title: String, _ detail: String, _ loop: Double, _ make: @escaping (Double) -> Scene) {
            a.append(AnimationItem(id: id, group: g, title: title, detail: detail, loop: loop, make: make))
        }
        let ready = L("Pronto", "Ready"), waitingPrompt = L("Esperando seu prompt", "Waiting for your prompt")
        // States
        add("idle", g[0], ready, L("Olha pros lados, pula e dá uma voltinha", "Looks around, hops and takes a little stroll"), 16) {
            Scene(mood: .idle, t: $0, title: ready, subtitle: waitingPrompt) }
        add("working", g[0], L("Trabalhando", "Working"), L("Martela os tijolinhos enquanto o Claude trabalha", "Hammers away at the bricks while Claude works"), 6) {
            Scene(mood: .working, t: $0, title: L("Matutando...", "Pondering..."), subtitle: "$ npm test · 12s") }
        add("waiting", g[0], L("Precisa de você", "Needs you"), L("Dá de ombros com um balão de pergunta", "Shrugs with a question bubble"), 6) {
            Scene(mood: .waiting, t: $0, title: L("Precisa de você", "Needs you"), subtitle: L("O Claude está pedindo permissão", "Claude is asking for permission")) }
        add("done", g[0], L("Feito!", "Done!"), L("Comemora com confete e balança a bandeira", "Celebrates with confetti and waves the flag"), 9) {
            Scene(mood: .done, t: $0, title: L("Feito!", "Done!"), subtitle: L("Tudo pronto", "All set")) }
        add("sleep", g[0], L("Dormindo", "Sleeping"), L("Cochila depois de 10 minutos parado", "Dozes off after 10 idle minutes"), 8) {
            Scene(mood: .idle, t: $0, title: L("Dormindo", "Sleeping"), subtitle: L("zzz… manda um prompt pra me acordar", "zzz… send a prompt to wake me up"), sleeping: true) }
        add("sad", g[0], L("Com saudade", "Missing you"), L("Fica tristinho, com lágrima, depois de um dia sem prompts", "Gets a little sad, with a tear, after a day without prompts"), 6) {
            Scene(mood: .idle, t: $0, title: L("Com saudade", "Missing you"), subtitle: L("Tô com fome de prompt 🥺", "I'm hungry for prompts 🥺"), sad: true) }
        add("music", g[0], L("Curtindo música", "Enjoying music"), L("Balança no ritmo do Spotify ou do Música", "Bobs along to Spotify or Apple Music"), 4) {
            Scene(mood: .idle, t: $0, title: L("Curtindo", "Grooving"), subtitle: L("♪ Música — Artista", "♪ Song — Artist"), music: true) }
        // Dances
        let dances = [(L("Balanço", "Sway"), L("Pulinhos de um lado pro outro", "Little hops from side to side")),
                      (L("Robô", "Robot"), L("Poses travadas, mudando de um golpe", "Stiff poses that snap from one to the next")),
                      (L("Polichinelo", "Jumping jacks"), L("Braços pra cima e pernas abrindo", "Arms up and legs apart")),
                      ("Moonwalk", L("Desliza pra um lado olhando pro outro", "Glides one way while looking the other")),
                      ("Disco", L("Um braço pro alto e a mão na cintura", "One arm up high, the other hand on the hip"))]
        for (i, d) in dances.enumerated() {
            add("dance\(i)", g[1], d.0, d.1, danceDuration) {
                Scene(mood: .idle, t: 0, title: L("Uhuul!", "Woo-hoo!"), subtitle: d.0, dance: $0, danceStyle: i) }
        }
        // Moments
        add("coffee", g[2], L("Hora do café", "Coffee time"), L("Às 10h e às 15h, com uma xícara fumegante", "At 10am and 3pm, with a steaming mug"), 5.2) {
            Scene(mood: .idle, t: 0, title: L("Hora do café ☕", "Coffee time ☕"), subtitle: L("Bora uma pausa?", "Time for a break?"), special: .coffee, specialT: $0) }
        add("lunch", g[2], L("Hora do almoço", "Lunch time"), L("Ao meio-dia, com uma tigela e uma colher", "At noon, with a bowl and a spoon"), 4.4) {
            Scene(mood: .idle, t: 0, title: L("Hora do almoço 🍽️", "Lunch time 🍽️"), subtitle: L("Saco vazio não para em pé", "Can't code on an empty stomach"), special: .lunch, specialT: $0) }
        add("charge", g[2], L("Carregando", "Charging"), L("Come um raio quando você liga o carregador", "Eats a lightning bolt when you plug in the charger"), 3.6) {
            Scene(mood: .idle, t: 0, title: L("Nham! ⚡", "Yum! ⚡"), subtitle: L("Carregando", "Charging"), special: .charge, specialT: $0) }
        add("facepalm", g[2], L("Ops!", "Oops!"), L("Facepalm quando um comando falha", "Facepalms when a command fails"), 3.2) {
            Scene(mood: .working, t: 0, title: L("Ops!", "Oops!"), subtitle: L("Falhou: Exit code 1", "Failed: Exit code 1"), special: .facepalm, specialT: $0, alert: true) }
        add("rain", g[2], L("Chuva", "Rain"), L("Abre o guarda-chuva quando chove na sua cidade", "Opens an umbrella when it rains in your city"), 6) {
            Scene(mood: .idle, t: $0, title: ready, subtitle: waitingPrompt + " · 🌧️ 22°", rain: true) }
        add("sweat", g[2], L("Bateria baixa", "Low battery"), L("Sua frio abaixo de 15% de bateria", "Breaks a sweat below 15% battery"), 6) {
            Scene(mood: .idle, t: $0, title: ready, subtitle: L("Bateria baixa…", "Low battery…"), sweat: true) }
        // Costumes
        let costumes: [(Costume, String, String)] = [
            (.party, L("Chapéu de festa", "Party hat"), L("Aniversários, Ano Novo e o aniversário do Claude", "Birthdays, New Year and Claude's birthday")),
            (.santa, L("Gorro de Natal", "Santa hat"), L("Véspera e dia de Natal", "Christmas Eve and Christmas Day")),
            (.straw, L("Chapéu de palha", "Straw hat"), L("Santo Antônio, São João e São Pedro", "Brazil's June festivals")),
            (.witch, L("Chapéu de bruxa", "Witch hat"), "Halloween"),
            (.crown, L("Coroa", "Crown"), L("Dia de Reis", "Three Kings' Day (Brazil)")),
            (.mask, L("Máscara", "Mask"), L("Carnaval", "Carnival (Brazil)")),
            (.bunny, L("Orelhinhas", "Bunny ears"), L("Páscoa", "Easter")),
        ]
        for (i, c) in costumes.enumerated() {
            add("costume\(i)", g[3], c.1, c.2, 16) {
                Scene(mood: .idle, t: $0, title: c.1, subtitle: c.2, costume: c.0) }
        }
        return a
    }
}

/// A live preview of one scene, right on the card (white details turn grey in light mode).
struct SceneLoopView: NSViewRepresentable {
    let item: AnimationItem
    func makeNSView(context: Context) -> LoopView { LoopView(item: item) }
    func updateNSView(_ v: LoopView, context: Context) {}

    final class LoopView: NSView {
        let item: AnimationItem
        private let start = CACurrentMediaTime()
        private var timer: Timer?
        init(item: AnimationItem) {
            self.item = item
            super.init(frame: .zero)
            timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in self?.needsDisplay = true }
            RunLoop.main.add(timer!, forMode: .common)
        }
        required init?(coder: NSCoder) { fatalError() }
        deinit { timer?.invalidate() }
        override var isFlipped: Bool { true }
        override func draw(_ dirtyRect: NSRect) {
            guard let c = NSGraphicsContext.current?.cgContext else { return }
            Renderer.onLight = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .aqua
            defer { Renderer.onLight = false }
            let t = (CACurrentMediaTime() - start).truncatingRemainder(dividingBy: item.loop)
            Renderer.drawCentered(c, bounds: bounds.insetBy(dx: 4, dy: 6), scene: item.make(t))
        }
    }
}
