import AppKit
import SwiftUI

/// A sheet of paper, optionally with a big number and a "top" arrow.
struct PaperSheet: View {
    var fill: Color = .white
    var accent: Color
    var label: String? = nil
    var showsTopArrow = false
    var labelSize: CGFloat = 30

    var body: some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(fill)
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(accent, lineWidth: 2)
            )
            .overlay {
                if let label {
                    Text(label)
                        .font(.system(size: labelSize, weight: .black, design: .rounded))
                        .foregroundStyle(accent)
                }
            }
            .overlay(alignment: .top) {
                if showsTopArrow {
                    Image(systemName: "arrowtriangle.up.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(accent)
                        .padding(.top, 4)
                }
            }
            .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
    }
}

/// A simple printer with a sheet standing in its rear tray.
struct PrinterIllustration: View {
    let accent: Color
    let label: String
    var paperFill: Color = .white

    var body: some View {
        ZStack(alignment: .bottom) {
            PaperSheet(fill: paperFill, accent: accent, label: label, showsTopArrow: true, labelSize: 24)
                .frame(width: 48, height: 66)
                .offset(y: -40)
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(LinearGradient(colors: [Color(white: 0.80), Color(white: 0.58)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: 118, height: 52)
            Capsule()
                .fill(Color(white: 0.28))
                .frame(width: 70, height: 6)
                .offset(y: -12)
            Circle()
                .fill(accent)
                .frame(width: 8, height: 8)
                .offset(x: 44, y: -36)
        }
        .frame(width: 124, height: 120)
        .accessibilityHidden(true)
    }
}

/// An animated sheet being turned over the way the user should turn the stack.
struct FlipIllustration: View {
    /// When true the sheet turns like a book page and the tops stay up;
    /// otherwise it tips forwards and the tops end up pointing down.
    let topsUp: Bool

    var body: some View {
        TimelineView(.animation) { timeline in
            let angle = Self.angle(at: timeline.date.timeIntervalSinceReferenceDate)
            let flipped = angle > 90
            VStack(spacing: 10) {
                ZStack {
                    if flipped {
                        back.rotation3DEffect(.degrees(angle - 180), axis: axis, perspective: 0.45)
                    } else {
                        front.rotation3DEffect(.degrees(angle), axis: axis, perspective: 0.45)
                    }
                }
                .frame(width: 150, height: 150)

                Text(flipped
                     ? "Printed side away · tops \(topsUp ? "up" : "down")"
                     : "Printed side toward you · tops up")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityText))
    }

    private var accessibilityText: String {
        topsUp
            ? "Turn the stack around like a page so the printed side faces away and the tops stay up."
            : "Tip the stack forwards so the printed side faces away and the tops point down."
    }

    private var axis: (x: CGFloat, y: CGFloat, z: CGFloat) {
        topsUp ? (x: 0, y: 1, z: 0) : (x: 1, y: 0, z: 0)
    }

    private var front: some View {
        PaperSheet(fill: Brand.blue.opacity(0.14), accent: Brand.blue, label: "1", showsTopArrow: true, labelSize: 44)
            .overlay(alignment: .top) {
                Text("TOP").font(.system(size: 9, weight: .heavy)).foregroundStyle(Brand.blue).padding(.top, 15)
            }
            .frame(width: 86, height: 120)
    }

    /// What the user sees after turning the stack: the blank back,
    /// with page 1 faintly showing through the paper.
    private var back: some View {
        PaperSheet(fill: .white, accent: Color.gray.opacity(0.7))
            .overlay {
                Text("1")
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundStyle(Brand.blue.opacity(0.18))
                    .scaleEffect(x: topsUp ? -1 : 1, y: topsUp ? 1 : -1)
            }
            .overlay(alignment: topsUp ? .top : .bottom) {
                VStack(spacing: 1) {
                    if !topsUp {
                        Text("TOP").font(.system(size: 9, weight: .heavy))
                    }
                    Image(systemName: topsUp ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
                        .font(.system(size: 9))
                    if topsUp {
                        Text("TOP").font(.system(size: 9, weight: .heavy))
                    }
                }
                .foregroundStyle(Brand.red)
                .padding(4)
            }
            .frame(width: 86, height: 120)
    }

    /// Hold, turn over, hold, turn back: a 5-second loop.
    static func angle(at time: TimeInterval) -> Double {
        let t = time.truncatingRemainder(dividingBy: 5)
        func ease(_ x: Double) -> Double { x < 0.5 ? 2 * x * x : 1 - pow(-2 * x + 2, 2) / 2 }
        if t < 1.0 { return 0 }
        if t < 2.3 { return 180 * ease((t - 1.0) / 1.3) }
        if t < 4.2 { return 180 }
        return 180 * (1 - ease((t - 4.2) / 0.8))
    }
}

/// Two printed sheets and a tick.
struct DoneIllustration: View {
    var body: some View {
        ZStack {
            PaperSheet(fill: Brand.yellow.opacity(0.25), accent: Brand.yellow, label: "2", labelSize: 26)
                .frame(width: 58, height: 80)
                .rotationEffect(.degrees(8))
                .offset(x: 16, y: -4)
            PaperSheet(fill: Brand.blue.opacity(0.14), accent: Brand.blue, label: "1", labelSize: 26)
                .frame(width: 58, height: 80)
                .rotationEffect(.degrees(-6))
                .offset(x: -14)
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 40))
                .foregroundStyle(.white, Brand.green)
                .offset(x: 34, y: 34)
        }
        .frame(width: 124, height: 120)
        .accessibilityHidden(true)
    }
}
