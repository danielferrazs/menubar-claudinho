import Cocoa
import SwiftUI

/// Every animation the mascot has, for the "Animações" gallery in the app window.
struct AnimationItem: Identifiable {
    let id: String
    let group: String
    let title: String
    let detail: String
    let loop: Double                 // seconds before the preview starts over
    let make: (Double) -> Scene      // the scene at time t (0 ... loop)
}

enum AnimationCatalog {
    static let groups = ["Estados", "Danças", "Momentos", "Fantasias"]

    static let all: [AnimationItem] = {
        var a: [AnimationItem] = []
        func add(_ id: String, _ g: String, _ title: String, _ detail: String, _ loop: Double, _ make: @escaping (Double) -> Scene) {
            a.append(AnimationItem(id: id, group: g, title: title, detail: detail, loop: loop, make: make))
        }
        // States
        add("idle", "Estados", "Pronto", "Olha pros lados, pula e dá uma voltinha", 16) {
            Scene(mood: .idle, t: $0, title: "Pronto", subtitle: "Esperando seu prompt") }
        add("working", "Estados", "Trabalhando", "Martela os tijolinhos enquanto o Claude trabalha", 6) {
            Scene(mood: .working, t: $0, title: "Matutando...", subtitle: "$ npm test · 12s") }
        add("waiting", "Estados", "Precisa de você", "Dá de ombros com um balão de pergunta", 6) {
            Scene(mood: .waiting, t: $0, title: "Precisa de você", subtitle: "O Claude está pedindo permissão") }
        add("done", "Estados", "Feito!", "Comemora com confete e balança a bandeira", 9) {
            Scene(mood: .done, t: $0, title: "Feito!", subtitle: "Tudo pronto") }
        add("sleep", "Estados", "Dormindo", "Cochila depois de 10 minutos parado", 8) {
            Scene(mood: .idle, t: $0, title: "Dormindo", subtitle: "zzz… manda um prompt pra me acordar", sleeping: true) }
        add("sad", "Estados", "Com saudade", "Fica tristinho, com lágrima, depois de um dia sem prompts", 6) {
            Scene(mood: .idle, t: $0, title: "Com saudade", subtitle: "Tô com fome de prompt 🥺", sad: true) }
        add("music", "Estados", "Curtindo música", "Balança no ritmo do Spotify ou do Música", 4) {
            Scene(mood: .idle, t: $0, title: "Curtindo", subtitle: "♪ Música — Artista", music: true) }
        // Dances
        let dances = [("Balanço", "Pulinhos de um lado pro outro"), ("Robô", "Poses travadas, mudando de um golpe"),
                      ("Polichinelo", "Braços pra cima e pernas abrindo"), ("Moonwalk", "Desliza pra um lado olhando pro outro"),
                      ("Disco", "Um braço pro alto e a mão na cintura")]
        for (i, d) in dances.enumerated() {
            add("dance\(i)", "Danças", d.0, d.1, danceDuration) {
                Scene(mood: .idle, t: 0, title: "Uhuul!", subtitle: d.0, dance: $0, danceStyle: i) }
        }
        // Moments
        add("coffee", "Momentos", "Hora do café", "Às 10h e às 15h, com uma xícara fumegante", 5.2) {
            Scene(mood: .idle, t: 0, title: "Hora do café ☕", subtitle: "Bora uma pausa?", special: .coffee, specialT: $0) }
        add("lunch", "Momentos", "Hora do almoço", "Ao meio-dia, com uma tigela e uma colher", 4.4) {
            Scene(mood: .idle, t: 0, title: "Hora do almoço 🍽️", subtitle: "Saco vazio não para em pé", special: .lunch, specialT: $0) }
        add("charge", "Momentos", "Carregando", "Come um raio quando você liga o carregador", 3.6) {
            Scene(mood: .idle, t: 0, title: "Nham! ⚡", subtitle: "Carregando", special: .charge, specialT: $0) }
        add("facepalm", "Momentos", "Ops!", "Facepalm quando um comando falha", 3.2) {
            Scene(mood: .working, t: 0, title: "Ops!", subtitle: "Falhou: Exit code 1", special: .facepalm, specialT: $0, alert: true) }
        add("rain", "Momentos", "Chuva", "Abre o guarda-chuva quando chove na sua cidade", 6) {
            Scene(mood: .idle, t: $0, title: "Pronto", subtitle: "Esperando seu prompt · 🌧️ 22°", rain: true) }
        add("sweat", "Momentos", "Bateria baixa", "Sua frio abaixo de 15% de bateria", 6) {
            Scene(mood: .idle, t: $0, title: "Pronto", subtitle: "Bateria baixa…", sweat: true) }
        // Costumes
        let costumes: [(Costume, String, String)] = [
            (.party, "Chapéu de festa", "Aniversários, Ano Novo e o aniversário do Claude"),
            (.santa, "Gorro de Natal", "Véspera e dia de Natal"),
            (.straw, "Chapéu de palha", "Santo Antônio, São João e São Pedro"),
            (.witch, "Chapéu de bruxa", "Halloween"),
            (.crown, "Coroa", "Dia de Reis"),
            (.mask, "Máscara", "Carnaval"),
            (.bunny, "Orelhinhas", "Páscoa"),
        ]
        for (i, c) in costumes.enumerated() {
            add("costume\(i)", "Fantasias", c.1, c.2, 16) {
                Scene(mood: .idle, t: $0, title: c.1, subtitle: c.2, costume: c.0) }
        }
        return a
    }()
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
