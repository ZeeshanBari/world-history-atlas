import SwiftUI

@main
struct AtlasApp: App {
    var body: some Scene {
        WindowGroup {
            AtlasScreen().ignoresSafeArea()
        }
    }
}

private struct AtlasScreen: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> AtlasViewController { AtlasViewController() }
    func updateUIViewController(_ controller: AtlasViewController, context: Context) {}
}
