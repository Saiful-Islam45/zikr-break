import SwiftUI
import AppKit

/// The 3-minute break window content.
///
/// Two columns keep the dhikr counter and the wisdom card visible at the same
/// time. Both cards stretch to the full column height, so their top and bottom
/// edges line up no matter how long the verse or hadith is; overflowing text
/// scrolls inside its own card and the source row stays pinned to the bottom.
/// Dependencies are explicit so the view can be rendered and previewed in
/// isolation.
struct BreakView: View {
    @ObservedObject var scheduler: BreakScheduler
    @ObservedObject var settings: AppSettings
    @ObservedObject var zikrSession: ZikrSession
    let card: WisdomCard?
    let onEndBreak: () -> Void

    var body: some View {
        ZStack {
            Theme.backgroundGradient.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                    .padding(.bottom, 14)

                HStack(alignment: .top, spacing: 18) {
                    ZikrCounterView(
                        session: zikrSession,
                        showEnglish: settings.showEnglish,
                        playSound: settings.playSound
                    )
                    .frame(width: 390)

                    wisdomSection
                        .frame(maxWidth: .infinity)
                }
                .frame(maxHeight: .infinity)
                .padding(.horizontal, 24)

                footer
                    .padding(.horizontal, 24)
                    .padding(.top, 6)
                    .padding(.bottom, 20)
            }
        }
        .frame(width: Theme.breakSize.width, height: Theme.breakSize.height)
        .preferredColorScheme(.dark)
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text("যিকর বিরতি")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.cream)
                Text("কাজ থেকে একটু বিরতি নিন")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.creamDim)
            }

            Spacer()

            ZStack {
                ProgressRing(progress: breakProgress, size: 58, lineWidth: 5)
                Text(scheduler.countdownText)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.cream)
                    .monospacedDigit()
            }
            .accessibilityLabel("Break time remaining")
            .accessibilityValue(scheduler.countdownText)
        }
    }

    private var breakProgress: Double {
        guard settings.breakDuration > 0 else { return 0 }
        return scheduler.remaining / settings.breakDuration
    }

    // MARK: - Wisdom

    @ViewBuilder
    private var wisdomSection: some View {
        if let card {
            WisdomCardView(card: card, showEnglish: settings.showEnglish)
        } else {
            SectionCard(fillHeight: true) {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text("কনটেন্ট লোড হচ্ছে…")
                        .font(Theme.bangla(13))
                        .foregroundStyle(Theme.creamDim)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 12) {
            Button("কাজে ফিরুন", action: onEndBreak)
                .buttonStyle(GoldButtonStyle())

            Spacer()

            HStack(spacing: 5) {
                Image(systemName: settings.autoCloseBreaks ? "timer" : "hand.raised.fill")
                    .font(.system(size: 10))
                Text(settings.autoCloseBreaks
                     ? "বিরতি শেষে স্বয়ংক্রিয়ভাবে বন্ধ হবে"
                     : "বিরতি শেষে নিজে বন্ধ করুন")
                    .font(.system(size: 10))
            }
            .foregroundStyle(Theme.creamDim)
            .multilineTextAlignment(.trailing)
        }
    }
}

/// Primary gold action button.
struct GoldButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.emeraldDeep)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(Capsule().fill(Theme.gold.opacity(configuration.isPressed ? 0.8 : 1)))
            .contentShape(Capsule())
    }
}
