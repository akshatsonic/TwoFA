import SwiftUI

/// One row in the menu bar dropdown: account name, live rotating code, a
/// countdown ring, and click-anywhere-to-copy behavior.
struct CodeRow: View {
    let account: Account
    let now: Date
    let isCopied: Bool
    let onCopy: () -> Void

    @EnvironmentObject private var store: AccountStore
    @State private var hovering = false

    var body: some View {
        Button(action: onCopy) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(account.displayTitle)
                        .fontWeight(.medium)
                        .lineLimit(1)
                    if let subtitle = account.displaySubtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(hovering ? .white.opacity(0.85) : .secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)

                if isCopied {
                    Label("Copied", systemImage: "checkmark")
                        .font(.system(.body, design: .monospaced))
                        .fontWeight(.semibold)
                } else {
                    Text(TOTPGenerator.formatted(store.code(for: account)))
                        .font(.system(.body, design: .monospaced))
                        .fontWeight(.semibold)
                        .monospacedDigit()

                    if hovering {
                        Image(systemName: "doc.on.doc")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }

                CountdownRing(period: account.period, now: now, tinted: hovering)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
            .background(hovering ? Color.accentColor : Color.clear)
            .foregroundStyle(hovering ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("Click to copy \(account.displayTitle)'s current code")
    }
}

/// Small ring showing how much time is left before the code rotates.
struct CountdownRing: View {
    let period: Int
    let now: Date
    var tinted: Bool = false

    private var fraction: Double {
        TOTPGenerator.fractionRemaining(period: period, date: now)
    }

    private var isExpiringSoon: Bool {
        TOTPGenerator.secondsRemaining(period: period, date: now) <= 5
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(ringBackground, lineWidth: 2)
            Circle()
                .trim(from: 0, to: max(fraction, 0.01))
                .stroke(ringForeground, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: 16, height: 16)
        .animation(.linear(duration: 0.9), value: fraction)
    }

    private var ringBackground: Color {
        tinted ? Color.white.opacity(0.35) : Color.secondary.opacity(0.3)
    }

    private var ringForeground: Color {
        if isExpiringSoon { return .red }
        return tinted ? .white : .accentColor
    }
}
