import SwiftUI

enum ProgressSection: String, CaseIterable, Identifiable {
    case goals = "Goals"
    case reports = "Reports"
    case badges = "Badges"

    var id: Self { self }
}

/// One home for planning, analysis and achievements, with one navigation owner.
struct ProgressHubView: View {
    @Environment(\.palette) private var palette
    @Binding var section: ProgressSection
    @Binding var openGoalEditor: Bool
    #if os(macOS)
    @State private var shareRequested = false
    #endif

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Progress section", selection: $section) {
                    ForEach(ProgressSection.allCases) { section in
                        Text(LocalizedStringKey(section.rawValue)).tag(section)
                    }
                }
                .pickerStyle(.segmented).labelsHidden()
                #if os(macOS)
                .frame(maxWidth: 360)
                .controlSize(.regular)
                #endif
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .accessibilityIdentifier("progress.sections")
                .hapticFeedback(.selection, trigger: section)
                #if os(macOS)
                // In the window toolbar this button sat beside the close buttons
                // and pushed the whole page down whenever Reports opened.
                .frame(maxWidth: .infinity)
                .overlay {
                    if section == .reports {
                        Button("Share stats", systemImage: "square.and.arrow.up") { shareRequested = true }
                            .buttonStyle(MacIconButtonStyle())
                            .help("Share stats")
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .padding(.horizontal, 16)
                            .macPageColumn()
                            .modifier(MacHeaderGutter())
                    }
                }
                // Cards fade out under the switch instead of being cut off.
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [palette.background, palette.background.opacity(0)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: 16).offset(y: 16)
                        .allowsHitTesting(false)
                }
                .zIndex(1)
                #endif

                Group {
                    switch section {
                    case .goals: GoalsPaceView(openGoalEditor: $openGoalEditor)
                    case .reports:
                        #if os(macOS)
                        InsightsView(shareRequested: $shareRequested)
                        #else
                        InsightsView()
                        #endif
                    case .badges: BadgesView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(palette.background)
            .navigationTitle("Progress")
            .inlineNavigationTitle()
        }
        .tint(palette.accent)
        .fontDesign(palette.fontDesign)
    }
}
