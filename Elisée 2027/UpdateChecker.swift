import Foundation

/// Mise à jour disponible sur l'App Store.
struct AvailableUpdate: Equatable {
    let version: String
    let storeURL: URL
}

/// iOS n'a pas d'API de mise à jour in-app (contrairement à Android) : on interroge l'API publique
/// iTunes Lookup avec le bundle id de l'app, on compare la version publiée à la version installée,
/// et l'écran affiche une alerte qui ouvre la fiche App Store.
/// Aucune donnée utilisateur n'est envoyée : seul le bundle id (public) part dans la requête.
enum UpdateChecker {
    private static let dismissedVersionKey = "dismissedUpdateVersion"

    private struct LookupResponse: Decodable {
        struct Item: Decodable {
            let version: String
            let trackViewUrl: String
        }
        let results: [Item]
    }

    /// `nil` si l'app est à jour, pas (encore) publiée, hors-ligne, ou si l'utilisateur a déjà
    /// repoussé cette version précise ("Plus tard").
    static func check() async -> AvailableUpdate? {
        guard
            let bundleId = Bundle.main.bundleIdentifier,
            let installed = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String,
            var components = URLComponents(string: "https://itunes.apple.com/lookup")
        else { return nil }

        components.queryItems = [
            URLQueryItem(name: "bundleId", value: bundleId),
            URLQueryItem(name: "country", value: "fr"),
        ]
        guard let url = components.url else { return nil }

        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        request.cachePolicy = .reloadIgnoringLocalCacheData

        guard
            let (data, _) = try? await URLSession.shared.data(for: request),
            let item = (try? JSONDecoder().decode(LookupResponse.self, from: data))?.results.first,
            let storeURL = URL(string: item.trackViewUrl),
            isVersion(item.version, newerThan: installed),
            UserDefaults.standard.string(forKey: dismissedVersionKey) != item.version
        else { return nil }

        return AvailableUpdate(version: item.version, storeURL: storeURL)
    }

    /// "Plus tard" : ne repropose pas cette version, seulement une version plus récente.
    static func dismiss(_ update: AvailableUpdate) {
        UserDefaults.standard.set(update.version, forKey: dismissedVersionKey)
    }

    /// Comparaison numérique composante par composante ("4.10" > "4.9", "4.0.1" > "4.0").
    static func isVersion(_ candidate: String, newerThan installed: String) -> Bool {
        candidate.compare(installed, options: .numeric) == .orderedDescending
    }
}
