import SwiftUI
import AppKit

/// The dhikr counter card: Arabic phrase, meanings, tap counter with an
/// optional authored target, reset / re-roll, and today's total.
///
/// The card fills the height of the break column so it lines up with the
/// wisdom card. The phrase and its meanings scroll if they need more room;
/// the counter, its actions, the daily total and the source link stay pinned
/// so the primary controls are always reachable.
struct ZikrCounterView: View {
    @ObservedObject var session: ZikrSession
    var showEnglish: Bool
    var playSound: Bool = true

    @State private var pulse = false

    var body: some View {
        SectionCard(padding: 0, fillHeight: true) {
            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 18)
                    .padding(.top, 16)
                    .padding(.bottom, 10)

                GeometryReader { proxy in
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 10) {
                            Spacer(minLength: 0)

                            ArabicText(text: session.zikr.arabic, size: 24)

                            Text(session.zikr.transliteration)
                                .font(.system(size: 12, weight: .regular, design: .serif))
                                .italic()
                                .foregroundStyle(Theme.creamDim)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)

                            Text(session.zikr.banglaMeaning)
                                .font(Theme.bangla(15))
                                .foregroundStyle(Theme.cream)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)

                            if showEnglish {
                                Text(session.zikr.englishMeaning)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Theme.creamDim)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            if session.hasReachedTarget {
                                Label("লক্ষ্য পূর্ণ হয়েছে", systemImage: "checkmark.seal.fill")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Theme.gold)
                                    .transition(.opacity)
                            }

                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 4)
                        .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                    }
                }
                .frame(maxHeight: .infinity)

                counterButton
                    .padding(.top, 4)

                HStack(spacing: 10) {
                    Button("রিসেট") { session.reset() }
                        .buttonStyle(SoftButtonStyle())
                    Button("নতুন যিকর") { session.reroll() }
                        .buttonStyle(SoftButtonStyle())
                }
                .padding(.top, 10)

                footer
            }
        }
    }

    private var header: some View {
        HStack {
            Badge(text: "জিকির", systemImage: "circle.hexagongrid.fill")
            Spacer()
            if let target = session.targetCount {
                Text("লক্ষ্য \(String(target)) বার")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.creamDim)
            }
        }
    }

    /// Pinned to the bottom of the card: ornament, daily total and provenance.
    private var footer: some View {
        VStack(spacing: 6) {
            Ornament()

            Text("আজকের মোট: \(String(session.todayTotal)) বার")
                .font(.system(size: 11))
                .foregroundStyle(Theme.creamDim)
                .padding(.top, 2)

            SourceLinkRow(source: session.zikr.source)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 16)
    }

    private var counterButton: some View {
        Button {
            session.tap()
            if playSound { NSSound(named: "Tink")?.play() }
            withAnimation(.spring(response: 0.22, dampingFraction: 0.55)) { pulse.toggle() }
        } label: {
            ZStack {
                ProgressRing(progress: session.progress, size: 100, lineWidth: 6)
                VStack(spacing: 0) {
                    Text("\(session.count)")
                        .font(.system(size: 36, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.cream)
                        .contentTransition(.numericText())
                    Text(session.targetCount.map { "/ \(String($0))" } ?? "বার")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Theme.creamDim)
                }
            }
            .frame(width: 122, height: 122)
            .contentShape(Circle())
            .scaleEffect(pulse ? 0.96 : 1)
        }
        .buttonStyle(.plain)
        .help("Tap or press Space to count")
        .accessibilityLabel("Zikr counter")
        .accessibilityValue("\(session.count)")
    }
}

/// Understated pill button used inside the break card.
struct SoftButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Theme.cream)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                Capsule().fill(Color.white.opacity(configuration.isPressed ? 0.16 : 0.08))
            )
            .overlay(Capsule().stroke(Color.white.opacity(0.10), lineWidth: 1))
            .contentShape(Capsule())
    }
}