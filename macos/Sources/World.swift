import Cocoa

// MARK: - Weather (Open-Meteo: free, no account). Only runs once you type a city in Ajustes.

import Combine

enum WeatherKind { case rain, sun, cold, mild }

final class WeatherStore: ObservableObject {
    static let shared = WeatherStore()
    enum Status { case off, loading, ok, notFound, failed }
    @Published private(set) var kind: WeatherKind?
    @Published private(set) var temperature: Int?
    @Published private(set) var status: Status = .off
    /// The place it found, e.g. "Campinas, São Paulo".
    @Published private(set) var place = UserDefaults.standard.string(forKey: "weather.place") ?? ""
    private var timer: Timer?

    static var city: String {
        get { UserDefaults.standard.string(forKey: "weather.city") ?? "" }
        set {
            UserDefaults.standard.set(newValue, forKey: "weather.city")
            UserDefaults.standard.removeObject(forKey: "weather.coords")
            UserDefaults.standard.removeObject(forKey: "weather.place")
            shared.place = ""
            shared.refresh()
        }
    }

    var emoji: String {
        switch kind {
        case .rain: return "🌧️"
        case .sun: return "☀️"
        case .cold: return "🧣"
        case .mild: return "⛅"
        case nil: return ""
        }
    }

    var summary: String {
        guard let t = temperature else { return "" }
        let what: String
        switch kind {
        case .rain: what = L("chovendo", "raining")
        case .sun: what = L("sol forte", "sunny")
        case .cold: what = L("frio", "cold")
        default: what = L("tempo ameno", "mild")
        }
        return "\(emoji) \(t)° · \(what)"
    }

    func start() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 30 * 60, repeats: true) { [weak self] _ in self?.refresh() }
    }

    func refresh() {
        let city = Self.city.trimmingCharacters(in: .whitespaces)
        guard Settings.on(Settings.weather), !city.isEmpty else {
            kind = nil; temperature = nil; status = .off
            return
        }
        status = .loading
        coords(for: city) { [weak self] c in
            guard let self else { return }
            guard let c else { self.status = .notFound; self.kind = nil; self.temperature = nil; return }
            var u = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
            u.queryItems = [.init(name: "latitude", value: "\(c.0)"), .init(name: "longitude", value: "\(c.1)"),
                            .init(name: "current", value: "temperature_2m,weather_code,is_day")]
            URLSession.shared.dataTask(with: u.url!) { data, _, _ in
                guard let data, let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let cur = o["current"] as? [String: Any],
                      let temp = (cur["temperature_2m"] as? NSNumber)?.doubleValue,
                      let code = (cur["weather_code"] as? NSNumber)?.intValue else {
                    return DispatchQueue.main.async { self.status = .failed }
                }
                let day = ((cur["is_day"] as? NSNumber)?.intValue ?? 1) == 1
                let k: WeatherKind
                if (51...67).contains(code) || (80...82).contains(code) || code >= 95 { k = .rain }
                else if temp <= 17 { k = .cold }
                else if code <= 1, day, temp >= 24 { k = .sun }
                else { k = .mild }
                DispatchQueue.main.async {
                    self.kind = k
                    self.temperature = Int(temp.rounded())
                    self.status = .ok
                    NotificationCenter.default.post(name: .statsChanged, object: nil)
                }
            }.resume()
        }
    }

    /// "City" or "City, State" -> coordinates (cached). With a state, picks the city in that state.
    private func coords(for query: String, _ done: @escaping ((Double, Double)?) -> Void) {
        if let c = UserDefaults.standard.array(forKey: "weather.coords") as? [Double], c.count == 2 { return done((c[0], c[1])) }
        let parts = query.split(separator: ",", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
        let name = parts[0], region = parts.count > 1 ? parts[1] : ""
        func fold(_ s: String) -> String { s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil) }
        var u = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        u.queryItems = [.init(name: "name", value: name), .init(name: "count", value: "20"), .init(name: "language", value: Lang.pt ? "pt" : "en")]
        URLSession.shared.dataTask(with: u.url!) { data, _, _ in
            let results = (data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }?["results"] as? [[String: Any]]) ?? []
            let pick = region.isEmpty ? results.first : (results.first { r in
                let a = fold((r["admin1"] as? String) ?? ""), c = fold((r["country"] as? String) ?? ""), cc = fold((r["country_code"] as? String) ?? "")
                let want = fold(region)
                return a.contains(want) || want.contains(a) && !a.isEmpty || c == want || cc == want
            } ?? results.first)
            guard let r = pick, let lat = (r["latitude"] as? NSNumber)?.doubleValue, let lon = (r["longitude"] as? NSNumber)?.doubleValue
            else { return DispatchQueue.main.async { done(nil) } }
            let place = [r["name"] as? String, r["admin1"] as? String].compactMap { $0 }.joined(separator: ", ")
            DispatchQueue.main.async {
                UserDefaults.standard.set([lat, lon], forKey: "weather.coords")
                UserDefaults.standard.set(place, forKey: "weather.place")
                self.place = place
                done((lat, lon))
            }
        }.resume()
    }
}

// MARK: - Music (Spotify or Apple Music, asked over AppleScript; macOS asks your permission once)

final class MusicStore {
    static let shared = MusicStore()
    private(set) var nowPlaying: String?          // "Song — Artist" while something is playing
    private var timer: Timer?

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in self?.poll() }
        poll()
    }

    private func poll() {
        guard Settings.on(Settings.music) else { nowPlaying = nil; return }
        // Only ask apps that are already open, so this never launches them.
        let players = [("com.spotify.client", "Spotify"), ("com.apple.Music", "Music")]
        for (id, _) in players where !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty {
            let src = """
            tell application id "\(id)"
                if player state is playing then return (name of current track) & " — " & (artist of current track)
            end tell
            return ""
            """
            var err: NSDictionary?
            if let s = NSAppleScript(source: src)?.executeAndReturnError(&err).stringValue, !s.isEmpty {
                nowPlaying = s
                return
            }
        }
        nowPlaying = nil
    }
}
