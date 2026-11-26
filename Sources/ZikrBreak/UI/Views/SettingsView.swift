import SwiftUI
import AppKit

/// Settings window: schedule, break behavior, content refresh and sources.
///
/// Two columns keep the whole panel visible without scrolling on a laptop
/// display: schedule + behavior on the left, content + credits on the right.
struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var content: ContentRepository
    @ObservedObject var loginItem: LoginItemManager
    var onOpenBreak: () -> Void = {}

    var body: some View {
        ZStack {
            Theme.backgroundGradient.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 14) {
                header

                HStack(alignment: .top, spacing: 16) {
                    VStack(spacing: 14) {
                        scheduleSection
                        behaviorSection
                    }
                    .frame(width: 372)

                    VStack(spacing: 14) {
                        contentSection
                        aboutSection
                        systemSection
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(22)
        }
        .frame(width: Theme.settingsSize.width, height: Theme.settingsSize.height)
        .preferredColorScheme(.dark)
        .onAppear { loginItem.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            loginItem.refresh()
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Image(systemName: "moon.stars.fill")
                        .foregroundStyle(Theme.gold)
                    Text("সেটিংস")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(Theme.cream)
                }
                Text("Zikr Break")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.creamDim)
            }

            Spacer()

            Button(action: onOpenBreak) {
                HStack(spacing: 6) {
                    Image(systemName: "moon.zzz.fill")
                    Text("বিরতি কার্ড খুলুন")
                }
            }
            .buttonStyle(SoftButtonStyle())
            .help("Open the break card immediately")
        }
    }

    // MARK: - Schedule

    private var scheduleSection: some View {
        SectionCard {
            VStack(alignment: .leading, spacing: 14) {
                sectionTitle("সময়সূচি", icon: "clock")

                minuteRow(
                    title: "কাজের সময়",
                    value: $settings.workMinutes,
                    range: 1...120
                )

                minuteRow(
                    title: "বিরতির সময়",
                    value: $settings.breakMinutes,
                    range: 1...30
                )
            }
        }
    }

    // MARK: - Behavior

    private var behaviorSection: some View {
        SectionCard {
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("বিরতির আচরণ", icon: "slider.horizontal.3")

                toggleRow(
                    "বিরতি শেষে স্বয়ংক্রিয়ভাবে বন্ধ",
                    detail: "বন্ধ না করলে নিজে “কাজে ফিরুন” চাপতে হবে",
                    isOn: $settings.autoCloseBreaks
                )
                toggleRow("শুরুর শব্দ", detail: "বিরতি শুরু হলে মৃদু শব্দ", isOn: $settings.playSound)
                toggleRow("ইংরেজি অনুবাদ দেখান", detail: "বাংলার সাথে ইংরেজি অর্থ", isOn: $settings.showEnglish)
                toggleRow("চালু হলে টাইমার শুরু", detail: "অ্যাপ চালু হলে কাজের সময় গণনা শুরু", isOn: $settings.startAtLaunch)
            }
        }
    }

    // MARK: - System

    private var systemSection: some View {
        SectionCard {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("সিস্টেম", icon: "power")

                Toggle(isOn: Binding(
                    get: { loginItem.isEnabled },
                    set: { loginItem.setEnabled($0) }
                )) {
                    settingLabel("লগইনে চালু করুন", detail: loginItem.statusDetail)
                }
                .toggleStyle(.switch)
                .tint(Theme.gold)

                if loginItem.lastError != nil || !loginItem.isEnabled {
                    HStack(spacing: 8) {
                        if let error = loginItem.lastError {
                            Text(error)
                                .font(.system(size: 10))
                                .foregroundStyle(Color(red: 0.95, green: 0.62, blue: 0.52))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 4)
                        Button("Login Items…") {
                            loginItem.openSystemSettings()
                        }
                        .buttonStyle(SoftButtonStyle())
                    }
                }
            }
        }
    }

    // MARK: - Content

    private var contentSection: some View {
        SectionCard {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("কনটেন্ট", icon: "books.vertical")

                Text("মোট কার্ড: \(String(content.count)) · হাদিস: \(String(content.hadithCount)) · কুরআন: \(String(content.quranCount))")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.creamDim)

                if content.isRefreshing {
                    Text("নতুন কনটেন্ট আনা হচ্ছে…")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.gold)
                } else if let lastRefresh = content.lastRefresh {
                    Text("সর্বশেষ আপডেট: \(lastRefresh.formatted(date: .abbreviated, time: .shortened))")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.creamDim)
                } else {
                    Text("নেটওয়ার্ক ছাড়াও বিল্ট-ইন কনটেন্ট কাজ করবে।")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.creamDim)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button {
                    Task { await content.refresh() }
                } label: {
                    HStack(spacing: 6) {
                        if content.isRefreshing {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text(content.isRefreshing ? "রিফ্রেশ হচ্ছে…" : "এখনই রিফ্রেশ করুন")
                    }
                }
                .buttonStyle(SoftButtonStyle())
                .disabled(content.isRefreshing)
                .padding(.top, 2)
            }
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        SectionCard {
            VStack(alignment: .leading, spacing: 7) {
                sectionTitle("সূত্র ও কৃতজ্ঞতা", icon: "heart.text.square")

                sourceLine("হাদিস", "HadeethEnc.com", "https://hadeethenc.com/bn/home")
                sourceLine("কুরআন", "AlQuran Cloud · Muhiuddin Khan / Saheeh International", "https://alquran.cloud")
                sourceLine("জিকিরের সূত্র", "Sunnah.com", "https://sunnah.com")

                Text("অনুবাদগুলো অর্থের অনুবাদ; মূল আরবি পাঠই প্রামাণ্য। হাদিসের পাঠ অপরিবর্তিত রাখা হয়েছে এবং প্রতিটি কার্ডে মূল সূত্রের লিংক দেওয়া আছে।")
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.creamDim.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
        }
    }

    // MARK: - Building blocks

    private func sectionTitle(_ text: String, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.gold)
            Text(text)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.gold)
        }
    }

    private func minuteRow(
        title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>
    ) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.cream)

            Spacer()

            StepperPill(value: value, range: range)

            Text("মিনিট")
                .font(.system(size: 11))
                .foregroundStyle(Theme.creamDim)
                .frame(width: 34, alignment: .leading)
        }
    }

    private func settingLabel(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(Theme.cream)
                .fixedSize(horizontal: false, vertical: true)
            Text(detail)
                .font(.system(size: 10.5))
                .foregroundStyle(Theme.creamDim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func toggleRow(_ title: String, detail: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            settingLabel(title, detail: detail)
        }
        .toggleStyle(.switch)
        .tint(Theme.gold)
    }

    private func sourceLine(_ label: String, _ name: String, _ urlString: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("\(label):")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Theme.creamDim)
            if let url = URL(string: urlString) {
                Link(name, destination: url)
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.gold)
                    .lineLimit(2)
            }
        }
    }
}

/// Compact − / + control used for minute values.
private struct StepperPill: View {
    @Binding var value: Double
    let range: ClosedRange<Double>

    var body: some View {
        HStack(spacing: 6) {
            button("minus", enabled: value > range.lowerBound) {
                value = max(range.lowerBound, value - 1)
            }

            Text(String(Int(value)))
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.cream)
                .monospacedDigit()
                .frame(minWidth: 22)

            button("plus", enabled: value < range.upperBound) {
                value = min(range.upperBound, value + 1)
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(Capsule().fill(Color.white.opacity(0.08)))
        .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1))
    }

    private func button(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(enabled ? Theme.cream : Theme.creamDim.opacity(0.4))
                .frame(width: 18, height: 18)
                .background(Circle().fill(Color.white.opacity(enabled ? 0.10 : 0.03)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}
