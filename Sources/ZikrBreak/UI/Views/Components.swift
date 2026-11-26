import SwiftUI

// MARK: - ProgressRing

struct ProgressRing: View {
    let progress: Double
    var size: CGFloat = 96
    var lineWidth: CGFloat = 8
    var tint: Color = Theme.gold

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.12), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(1, progress)))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.25), value: progress)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - SectionCard

struct SectionCard<Content: View>: View {
    var padding: CGFloat = 18
    var fillHeight: Bool = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(
                maxWidth: .infinity,
                maxHeight: fillHeight ? .infinity : nil,
                alignment: .top
            )
            .background(
                RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                    .fill(Theme.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                    .stroke(Theme.gold.opacity(0.22), lineWidth: 1)
            )
    }
}

// MARK: - Badge

struct Badge: View {
    let text: String
    var systemImage: String?

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage).font(.system(size: 10, weight: .semibold))
            }
            Text(text)
                .font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(Theme.emeraldDeep)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(Capsule().fill(Theme.gold))
    }
}

// MARK: - SourceLinkRow

/// Displays provenance and opens the original source in the browser.
struct SourceLinkRow: View {
    let source: SourceRef

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(source.displayLine)
                .font(.system(size: 11))
                .foregroundStyle(Theme.creamDim)
                .fixedSize(horizontal: false, vertical: true)

            Link(destination: source.url) {
                HStack(spacing: 4) {
                    Text("মূল সূত্র দেখুন")
                    Image(systemName: "arrow.up.right.square")
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.gold)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open source: \(source.collection) \(source.reference)")

            if let attribution = source.attribution {
                Text(attribution)
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.creamDim.opacity(0.75))
            }
        }
    }
}

// MARK: - ArabicText

struct ArabicText: View {
    let text: String
    var size: CGFloat = 26

    var body: some View {
        Text(text)
            .font(Theme.arabic(size))
            .foregroundStyle(Theme.cream)
            .multilineTextAlignment(.center)
            .lineSpacing(7)
            .environment(\.layoutDirection, .rightToLeft)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
    }
}

// MARK: - Ornament

struct Ornament: View {
    var body: some View {
        HStack(spacing: 10) {
            Rectangle()
                .fill(LinearGradient(colors: [.clear, Theme.gold.opacity(0.5)], startPoint: .leading, endPoint: .trailing))
                .frame(height: 1)
            Image(systemName: "sparkle")
                .font(.system(size: 9))
                .foregroundStyle(Theme.gold.opacity(0.8))
            Rectangle()
                .fill(LinearGradient(colors: [Theme.gold.opacity(0.5), .clear], startPoint: .leading, endPoint: .trailing))
                .frame(height: 1)
        }
    }
}