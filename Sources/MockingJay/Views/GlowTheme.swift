import AppKit
import MockingJayMac
import SwiftUI

/// White light with a blue halo rising from the bottom edge, like the light under a Mac's keys.
struct KeyGlow: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { space in
            LinearGradient(
                colors: [Color(nsColor: Glow.top), Color(nsColor: Glow.bottom)], startPoint: .top, endPoint: .bottom)
            .overlay {
                EllipticalGradient(
                    colors: [Color(nsColor: Glow.halo).opacity(scheme == .dark ? 0.34 : 0.3), .clear],
                    center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
                .frame(width: space.size.width * 1.5, height: space.size.height * 0.8)
                .position(x: space.size.width / 2, y: space.size.height)
            }
        }
        .clipped()
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// The app icon, which carries the detailed bird.
struct Logo: View {
    let size: CGFloat

    var body: some View {
        Image(nsImage: NSApplication.shared.applicationIconImage)
            .resizable().interpolation(.high).frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

struct BirdShape: Shape {
    func path(in rect: CGRect) -> Path { Path(BirdMark.path(in: rect)) }
}

/// The name beside the logo, at the top of a side list.
struct Masthead: View {
    var body: some View {
        HStack(spacing: 6) {
            Logo(size: 38)
            Text("MockingJay").font(.headline)
        }
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// The one button that moves things along. Return presses it.
    func mainAction() -> some View {
        buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
    }

    /// A lit panel on the glowing background.
    func glowCard(padding: CGFloat = 12) -> some View {
        self.padding(padding)
            .background(Color(nsColor: Glow.card), in: RoundedRectangle(cornerRadius: 10))
            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Color(nsColor: Glow.edge)) }
            .shadow(color: Color(nsColor: Glow.halo).opacity(0.18), radius: 8, y: 2)
    }

    /// For the outside of every window.
    func glowWindow() -> some View {
        background(KeyGlow()).tint(Color(nsColor: Glow.button))
    }
}
