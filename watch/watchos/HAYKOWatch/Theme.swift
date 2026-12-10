import SwiftUI

enum HAYKOTheme {
    // OLED black keeps the watch UI quieter and gives the HAYKO palette more contrast.
    static let background = Color.black
    static let surface = Color(red: 21 / 255, green: 57 / 255, blue: 45 / 255)
    static let surfaceRaised = Color(red: 42 / 255, green: 86 / 255, blue: 70 / 255)
    static let mint = Color(red: 105 / 255, green: 219 / 255, blue: 164 / 255)
    static let lime = Color(red: 227 / 255, green: 242 / 255, blue: 74 / 255)
    static let chalk = Color(red: 242 / 255, green: 245 / 255, blue: 238 / 255)
    static let muted = Color(red: 169 / 255, green: 194 / 255, blue: 182 / 255)
    static let scheduled = Color(red: 142 / 255, green: 188 / 255, blue: 255 / 255)
    static let danger = Color(red: 0.92, green: 0.25, blue: 0.25)
}

enum HAYKOFont {
    static func regular(_ size: CGFloat) -> Font {
        .custom("BricolageGrotesque-Regular", fixedSize: size)
    }

    static func semibold(_ size: CGFloat) -> Font {
        .custom("BricolageGrotesque-SemiBold", fixedSize: size)
    }

    static func bold(_ size: CGFloat) -> Font {
        .custom("BricolageGrotesque-Bold", fixedSize: size)
    }

    static func extraBold(_ size: CGFloat) -> Font {
        .custom("BricolageGrotesque-ExtraBold", fixedSize: size)
    }
}

struct HAYKOCardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(HAYKOTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(HAYKOTheme.mint.opacity(0.22), lineWidth: 1)
            }
    }
}

extension View {
    func haykoCard() -> some View { modifier(HAYKOCardModifier()) }

    func haykoScreen() -> some View {
        foregroundStyle(HAYKOTheme.chalk)
            .background(Color.black.ignoresSafeArea())
            .containerBackground(Color.black, for: .navigation)
    }
}
