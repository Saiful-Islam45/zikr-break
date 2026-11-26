import SwiftUI

/// A hadith or Qur'an verse with Arabic, Bangla, optional English and a
/// verifiable source link.
///
/// The card always fills the height of the break column, matching the dhikr
/// counter beside it. Long texts scroll inside the card while the header and
/// the source row stay pinned, so provenance is never hidden behind a scroll.
struct WisdomCardView: View {
    let card: WisdomCard
    var showEnglish: Bool

    var body: some View {
        SectionCard(padding: 0, fillHeight: true) {
            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 18)
                    .padding(.top, 16)
                    .padding(.bottom, 10)

                GeometryReader { proxy in
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 12) {
                            Spacer(minLength: 0)

                            text

                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 12)
                        .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                    }
                }
                .frame(maxHeight: .infinity)

                Ornament()
                    .padding(.horizontal, 18)
                    .padding(.bottom, 12)

                sourceRow
                    .padding(.horizontal, 18)
                    .padding(.bottom, 16)
            }
        }
    }

    // MARK: - Pieces

    private var header: some View {
        HStack {
            Badge(text: card.kind.badgeLabel, systemImage: card.kind.badgeSymbol)
            Spacer()
            if let grade = card.source.grade {
                Text(grade)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.creamDim)
            }
        }
    }

    private var text: some View {
        VStack(spacing: 12) {
            ArabicText(text: card.arabic, size: card.kind == .hadith ? 20 : 26)

            Text(card.bangla)
                .font(Theme.bangla(13.5))
                .foregroundStyle(Theme.cream)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            if showEnglish {
                Text(card.english)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.creamDim)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var sourceRow: some View {
        SourceLinkRow(source: card.source)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
