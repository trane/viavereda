import SwiftUI

struct BackgroundView: View {
    var body: some View {
        Image("Background")
            .resizable()
            .scaledToFill()
            .ignoresSafeArea()
    }
}

#Preview("Light Mode") {
    BackgroundView()
        .environment(\.colorScheme, .light)
}

#Preview("Dark Mode") {
    BackgroundView()
        .environment(\.colorScheme, .dark)
}
