import StoreKit
import SwiftUI

struct ContentView: View {
    @State private var viewModel = VoteViewModel()
    @Environment(\.requestReview) private var requestReview
    @Environment(\.openURL) private var openURL
    @State private var availableUpdate: AvailableUpdate?

    // L'alerte attend la fin de l'onboarding pour ne pas se superposer à l'accueil.
    private var showUpdateAlert: Binding<Bool> {
        Binding(
            get: { availableUpdate != nil && viewModel.onboardingDone },
            set: { if !$0 { availableUpdate = nil } }
        )
    }

    var body: some View {
        Group {
            if viewModel.onboardingDone {
                TabView {
                    VoteScreen(viewModel: viewModel)
                        .tabItem {
                            Label("Votes", systemImage: "checkmark.circle")
                        }
                    ProgressionScreen(viewModel: viewModel)
                        .tabItem {
                            Label("Progression", systemImage: "chart.line.uptrend.xyaxis")
                        }
                }
            } else {
                OnboardingScreen { viewModel.markOnboardingDone() }
            }
        }
        .animation(.easeInOut(duration: 0.3), value: viewModel.onboardingDone)
        // Propose la notation native (fenêtre système App Store), juste après le premier vote.
        .onChange(of: viewModel.shouldRequestReview) { _, shouldRequest in
            guard shouldRequest else { return }
            requestReview()
            viewModel.shouldRequestReview = false
        }
        // Mise à jour : vérifiée une fois par lancement, alerte avec lien vers l'App Store.
        .task { availableUpdate = await UpdateChecker.check() }
        .alert("Mise à jour disponible", isPresented: showUpdateAlert, presenting: availableUpdate) { update in
            Button("Mettre à jour") { openURL(update.storeURL) }
            Button("Plus tard", role: .cancel) { UpdateChecker.dismiss(update) }
        } message: { update in
            Text("La version \(update.version) d'Elisée 2027 est disponible sur l'App Store.")
        }
    }
}
