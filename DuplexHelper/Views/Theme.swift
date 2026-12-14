import AppKit
import SwiftUI

enum Brand {
    static let blue = Color(red: 0.00, green: 0.44, blue: 0.93)
    static let red = Color(red: 0.89, green: 0.25, blue: 0.24)
    static let yellow = Color(red: 0.97, green: 0.74, blue: 0.05)
    static let green = Color(red: 0.18, green: 0.67, blue: 0.33)
}

extension Step {
    var color: Color {
        switch self {
        case .side1: return Brand.blue
        case .flip: return Brand.red
        case .side2: return Brand.yellow
        case .done: return Brand.green
        }
    }

    /// Text colour that reads well on `color`.
    var onColor: Color { self == .side2 ? .black : .white }

    var title: String {
        switch self {
        case .side1: return "Print side 1"
        case .flip: return "Flip the stack"
        case .side2: return "Print side 2"
        case .done: return "Done"
        }
    }

    var badge: String {
        switch self {
        case .side1: return "1"
        case .flip: return "2"
        case .side2: return "3"
        case .done: return ""
        }
    }
}

/// Large, friendly, coloured button.
struct BigButtonStyle: ButtonStyle {
    var color: Color
    var textColor: Color = .white

    func makeBody(configuration: Configuration) -> some View {
        BigButton(configuration: configuration, color: color, textColor: textColor)
    }

    private struct BigButton: View {
        let configuration: ButtonStyleConfiguration
        let color: Color
        let textColor: Color
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.title3.weight(.bold))
                .foregroundStyle(textColor)
                .frame(maxWidth: .infinity, minHeight: 50)
                .padding(.horizontal, 16)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(color.opacity(configuration.isPressed ? 0.75 : 1))
                )
                .shadow(color: color.opacity(isEnabled ? 0.35 : 0), radius: 6, y: 3)
                .opacity(isEnabled ? 1 : 0.4)
                .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}

struct SectionTitle: View {
    let title: String
    let systemImage: String

    init(_ title: String, systemImage: String) {
        self.title = title
        self.systemImage = systemImage
    }

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.title2.weight(.bold))
    }
}

/// A tinted box with an icon and a sentence or two.
struct NoteView: View {
    let systemImage: String
    let color: Color
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(color)
            Text(text)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color.opacity(0.13)))
    }
}

extension Int {
    func counted(_ singular: String, _ plural: String? = nil) -> String {
        "\(self) \(self == 1 ? singular : (plural ?? singular + "s"))"
    }
}
