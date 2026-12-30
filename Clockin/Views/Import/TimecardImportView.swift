import Foundation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct TimecardImportView: View {
    @EnvironmentObject private var store: ClockStore
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss

    @State private var text = ""
    @State private var showsFileImporter = false
    @State private var errorMessage: String?
    @State private var reviewNotice: String?
    @State private var phase: Phase = .source
    @FocusState private var isEditingText: Bool

    /// Artik kayitlarin ayarlari. Zaman karti isin resmi kaydidir: donemde
    /// dosyada karsiligi olmayan her kayit, onceki dokumlerden kalanlar dahil,
    /// silinmek uzere secili gelir. Silme yine onizleme ve onaydan sonra olur;
    /// kullanici "Tumunu sakla" ya da "Sec" ile vazgecebilir.
    @State private var scope: ImportScope = .wholeRange
    @State private var leftoverAction: LeftoverAction = .deleteAll
    @State private var chosenLeftovers: Set<UUID> = []
    @State private var showsDeleteConfirmation = false
    /// Secimden cikarilan yeni/duzeltme satirlari. Mac'teki gibi hepsi secili
    /// baslar; bos kume "hepsini al" demek, boylece yeni bir satir sessizce
    /// disarida kalmaz.
    @State private var excluded: Set<UUID> = []

    private enum LeftoverAction: String, CaseIterable, Identifiable {
        case keep, choose, deleteAll
        var id: String { rawValue }
        var title: String {
            switch self {
            case .keep: String(localized: "Keep all", bundle: .app)
            case .choose: String(localized: "Choose", bundle: .app)
            case .deleteAll: String(localized: "Delete all", bundle: .app)
            }
        }
    }

    private enum Phase {
        case source
        case review(TimecardImportReview)
        case result(String)
    }

    init() {}

    @State private var selectionFeedback = HapticSignal()

    var body: some View {
        NavigationStack {
            Form {
                switch phase {
                case .source:
                    sourceSections
                case .review(let review):
                    reviewSections(review)
                case .result(let message):
                    Section("Import result") {
                        Text(message)
                            .textSelection(.enabled)
                        // Mac'te ayni dugme sayfanin altinda zaten var.
                        #if os(iOS)
                        Button("Done") { dismiss() }
                            .buttonStyle(PrimaryActionButtonStyle(palette: palette))
                        #endif
                    }
                    .listRowBackground(palette.surface)
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(palette.background)
            .sheetBars(Text(String(localized: "title.import", defaultValue: "Import timecards", bundle: .app)), macAccessory: {
                #if os(macOS)
                if case .review = phase { changeSourceButton }
                #endif
            }, cancel: {
                switch phase {
                case .source, .review:
                    Button("Cancel") { dismiss() }
                case .result:
                    #if os(macOS)
                    MacSheetEscape()
                    #else
                    EmptyView()
                    #endif
                }
            }, confirm: {
                switch phase {
                case .source:
                    Button("Review", action: reviewText)
                        .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                case .review(let review):
                    #if os(macOS)
                    // Says how much it imports and deletes; the page does not repeat it.
                    Button(importButtonTitle(review)) { requestConfirmation(review) }
                        .monospacedDigit()
                        .disabled(!canImport(review))
                    #else
                    Button("Import") {
                        requestConfirmation(review)
                    }
                    .disabled(!canImport(review))
                    #endif
                case .result:
                    Button("Done") { dismiss() }
                }
            })
            .celebrationBlocked(by: showsFileImporter || showsDeleteConfirmation)
            .fileImporter(
                isPresented: $showsFileImporter,
                allowedContentTypes: [.commaSeparatedText, .plainText]
            ) { result in
                Task { @MainActor in
                    readFile(result)
                }
            }
            .onChange(of: scope) { _, _ in rebuildReview() }
            .alert("Delete entries not in the file?", isPresented: $showsDeleteConfirmation) {
                Button("Cancel", role: .cancel) {}
                if case .review(let review) = phase {
                    Button("Import and delete \(removalIDs(review).count)", role: .destructive) {
                        confirm(review)
                    }
                }
            } message: {
                if case .review(let review) = phase {
                    Text("\(removalIDs(review).count) entries that are not in the file will be removed from this period. This cannot be undone.")
                }
            }
        }
        .hapticFeedback(selectionFeedback)
        .tint(palette.accent)
        .fontDesign(palette.fontDesign)
        .preferredColorScheme(palette.colorScheme)
        .hapticFeedback(.destructiveConfirmation, trigger: showsDeleteConfirmation) { _, new in new }
        // Ayarlar'dan da yeniden ice aktarma uyarisindan da ayni olcude acilir;
        // onizleme satirlari genislige ihtiyac duyar.
        .macPreferredSheetSize(width: 620, height: isFinished ? 240 : 728)
        #if DEBUG && os(macOS)
        .task { applyReviewFixture() }
        #endif
    }

    #if DEBUG && os(macOS)
    /// Review fixture: `--import-phase text|error|review|result` fills the
    /// import with invented rows. Nothing is saved.
    private func applyReviewFixture() {
        guard let name = MacReviewFixture.value("--import-phase"), MacReviewFixture.store != nil else { return }
        if name == "result" {
            phase = .result(String(localized: "Import finished.", bundle: .app))
            return
        }
        let days = store.sessions.suffix(3)
        guard name != "error", let first = days.first, let last = days.last else {
            text = "Clockin"
            // After the text change, which clears an earlier error.
            Task { reviewText() }
            return
        }
        let format = Date.FormatStyle(locale: Locale(identifier: "en_US_POSIX"))
        text = [first.start, last.start].map { day in
            let label = day.formatted(format.weekday(.wide).month(.wide).day())
            return "\(label.replacingOccurrences(of: ",", with: "")) Approved Project 09:00 11:45"
        }.joined(separator: "\n")
        if name == "review" { reviewText() }
    }
    #endif

    private var isFinished: Bool {
        if case .result = phase { true } else { false }
    }

    @ViewBuilder private var sourceSections: some View {
        #if os(macOS)
        // Altta kalan hata, sayfa acildigi gibi dururken gorunmuyordu.
        errorSection
        #endif
        Section {
            #if os(macOS)
            // Tek bir tanitim; satir cizgisi basligi metninden ayiriyordu.
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.title3)
                    .foregroundStyle(palette.accent)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Review before importing").font(.headline)
                    Text("Choose a CSV file or paste timecards. You can review new entries, corrections, and duplicates before saving anything.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
            #else
            Label("Review before importing", systemImage: "doc.text.magnifyingglass")
                .font(.headline)
            Text("Choose a CSV file or paste timecards. You can review new entries, corrections, and duplicates before saving anything.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            #endif
        }
        .listRowBackground(palette.surface)

        Section {
            Button {
                errorMessage = nil
                isEditingText = false
                showsFileImporter = true
            } label: {
                Label("Choose CSV file", systemImage: "folder")
            }
        } header: {
            Text("CSV file")
        } footer: {
            Text("UTF-8 CSV with Start Time and End Time columns containing ISO 8601 dates, such as 2026-09-10T09:00:00Z. Optional columns: Duration (milliseconds), Notes, and Time Sheet Source. Invalid rows are skipped.")
        }
        .listRowBackground(palette.surface)

        Section {
            // Sistem yapistirma dugmesi. `UIPasteboard.general.string` okumak
            // iOS'ta her seferinde "yapistirmaya izin ver" sorusu cikariyordu;
            // bu dugmeye basmak zaten izin sayildigi icin soru cikmaz.
            PasteButton(payloadType: String.self) { strings in
                let pasted = strings.joined(separator: "\n")
                Task { @MainActor in
                    if pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        errorMessage = String(localized: "The clipboard does not contain text.", bundle: .app)
                        Haptics.play(.validationFailed)
                    } else {
                        text = pasted
                        errorMessage = nil
                    }
                }
            }
            #if os(iOS)
            .buttonBorderShape(.capsule)
            #endif
            TextEditor(text: $text)
                .font(.body.monospaced())
                #if os(macOS)
                .frame(height: 130)
                .scrollIndicators(text.isEmpty ? .never : .automatic)
                #else
                .frame(minHeight: 180)
                #endif
                .scrollContentBackground(.hidden)
                .focused($isEditingText)
                .autocorrectionDisabled()
                .noAutocapitalization()
                .accessibilityLabel("Pasted timecards")
                .onChange(of: text) { _, _ in errorMessage = nil }
        } header: {
            Text("Pasted text")
        } footer: {
            VStack(alignment: .leading, spacing: 8) {
                Text("Copy one task or an entire timecards page with English weekday and month names, a status, source, and 24-hour start and end times. Rows may be on one line or split across lines.")
                Text("Example: Thursday September 10 Approved Project 09:00 17:00")
                Text("Include the page's date range with years when available. Otherwise, the importer infers the year from today's date. An end time before the start time ends the next day.")
            }
        }
        .listRowBackground(palette.surface)

        #if os(iOS)
        errorSection
        #endif
    }

    @ViewBuilder private var errorSection: some View {
        if let errorMessage {
            Section {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }
            .listRowBackground(palette.surface)
        }
    }

    @ViewBuilder private func reviewSections(_ review: TimecardImportReview) -> some View {
        Section {
            if let reviewNotice {
                Label(reviewNotice, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
            }
            Text(review.sourceTitle).font(.headline)
            if review.parsed.skippedRowCount > 0 {
                Label("\(review.parsed.skippedRowCount) rows could not be read. Deletion is disabled.",
                      systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
            }
            LabeledContent("Recognized entries", value: "\(review.sessions.count)")
            LabeledContent("Imported duration", value: DurationText.compact(review.duration))
            LabeledContent("Selected to import") {
                Text("\(selected(review).count) of \(review.summary.actionableItems.count) · \(DurationText.compact(selected(review).reduce(0) { $0 + $1.duration }))")
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(.snappy, value: excluded)
            }
            LabeledContent("New", value: "\(review.newItems.count)")
            LabeledContent("Matched • corrections", value: "\(review.matchedItems.count)")
            LabeledContent("Duplicate • skipped", value: "\(review.duplicateItems.count)")
            if let approved = review.approvedDuration {
                LabeledContent("Page Approved", value: DurationText.compact(approved))
                if !review.matchesApprovedTotal {
                    Label("Copied rows are partial, totals do not match.", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                } else {
                    Text("Copied rows match the page Approved total.")
                        .foregroundStyle(palette.accent)
                }
            }
        } header: {
            Text("Review import")
        } footer: {
            Text("Incoming records correct matched Clockin entries. Duplicates do not add another entry. The duration above includes all recognized rows, including duplicates.")
        }
        .listRowBackground(palette.surface)

        comparisonSection("New", items: review.newItems, selectable: true)
        comparisonSection("Matched • corrections", items: review.matchedItems, selectable: true)
        comparisonSection("Duplicate • skipped", items: review.duplicateItems, selectable: false)
        leftoverSections(review)

        // On the Mac both stand in the button strip, always in sight.
        #if os(iOS)
        Section {
            importButton(review)
            changeSourceButton
        }
        .listRowBackground(palette.surface)
        #endif
    }

    #if os(iOS)
    private func importButton(_ review: TimecardImportReview) -> some View {
        Button(importButtonTitle(review)) {
            requestConfirmation(review)
        }
        .buttonStyle(PrimaryActionButtonStyle(palette: palette))
        .buttonPressHaptic(false)
        .disabled(!canImport(review))
    }
    #endif

    private var changeSourceButton: some View {
        Button("Change source") {
            phase = .source
            errorMessage = nil
        }
        #if os(iOS)
        .buttonStyle(SecondaryActionButtonStyle(palette: palette))
        #endif
    }

    /// Dosyanin kapsadigi donemde duran, dosyada karsiligi olmayan kendi
    /// kayitlarin. Sayacla tutulan kayitlar unutulup acik kalabiliyor ya da
    /// hic girilmemis olabiliyor; resmi dokum gelince bunlarin ne olacagini
    /// kullanici burada secer.
    @ViewBuilder private func leftoverSections(_ review: TimecardImportReview) -> some View {
        Section {
            Picker("Period", selection: $scope.hapticSelection($selectionFeedback)) {
                ForEach(ImportScope.allCases) { Text($0.title).tag($0) }
            }
            .modifier(ImportChoiceStyle())
            if !review.allowsDeletions {
                Text("Deletion is disabled for incomplete timecards.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            if review.leftovers.isEmpty && review.allowsDeletions {
                Text("Every entry in this period is in the file.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else if !review.leftovers.isEmpty {
                Picker("These entries", selection: $leftoverAction.hapticSelection($selectionFeedback)) {
                    ForEach(LeftoverAction.allCases) { Text($0.title).tag($0) }
                }
                .modifier(ImportChoiceStyle())
                .disabled(!review.allowsDeletions)
                if review.allowsDeletions && leftoverAction == .deleteAll {
                    Label("\(review.leftovers.count) entries will be deleted. This cannot be undone.",
                          systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.orange)
                }
            }
        } header: {
            Text("Entries in this period")
        } footer: {
            if review.allowsDeletions {
                Text(String(localized: "Timecards are the record of your work. Entries in this period that the file does not contain are deleted, including entries from earlier imports and the second copy of a doubled entry. Matching entries take the file's times.", bundle: .app)
                     + " " + scope.explanation)
            } else {
                Text(scope.explanation)
            }
        }
        .listRowBackground(palette.surface)

        if !review.leftovers.isEmpty {
            Section {
                ForEach(review.leftovers) { session in
                    leftoverRow(session, allowsDeletion: review.allowsDeletions)
                        .disabled(!review.allowsDeletions)
                }
            } header: {
                Text("Not in the file (\(review.leftovers.count))")
            }
            .listRowBackground(palette.surface)
        }
    }

    @ViewBuilder private func leftoverRow(_ session: WorkSession, allowsDeletion: Bool) -> some View {
        let marked = allowsDeletion && (leftoverAction == .deleteAll
            || (leftoverAction == .choose && chosenLeftovers.contains(session.id)))
        HStack(spacing: 12) {
            if leftoverAction == .choose {
                Image(systemName: marked ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(marked ? .red : .secondary)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(session.start.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: AppLanguage.formatLocale)))
                    .font(.subheadline.weight(.medium))
                Text("\(DurationText.compact(session.duration)) · \(SessionDisplay.note(session).isEmpty ? String(localized: "No note", bundle: .app) : SessionDisplay.note(session))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if marked {
                Text("DELETE")
                    .font(.caption2.weight(.black))
                    .foregroundStyle(.red)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard allowsDeletion, leftoverAction == .choose else { return }
            selectionFeedback.send(.selection)
            if chosenLeftovers.contains(session.id) {
                chosenLeftovers.remove(session.id)
            } else {
                chosenLeftovers.insert(session.id)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(leftoverAction == .choose ? .isButton : [])
    }

    private func removalIDs(_ review: TimecardImportReview) -> Set<UUID> {
        guard review.allowsDeletions else { return [] }
        return switch leftoverAction {
        case .keep: []
        case .deleteAll: Set(review.leftovers.map(\.id))
        case .choose: chosenLeftovers.intersection(review.leftovers.map(\.id))
        }
    }

    private func importButtonTitle(_ review: TimecardImportReview) -> String {
        let count = removalIDs(review).count
        let chosen = selected(review).count
        if chosen == 0 { return count > 0 ? String(localized: "Delete \(count) without importing", bundle: .app) : String(localized: "Nothing selected", bundle: .app) }
        guard count > 0 else { return String(localized: "Import \(chosen) entries", bundle: .app) }
        return String(localized: "Import \(chosen) and delete \(count)", bundle: .app)
    }

    private func selected(_ review: TimecardImportReview) -> [WorkSession] {
        review.summary.sessionsToImport(excluding: excluded)
    }

    /// Hic secim yoksa ve silinecek bir sey de yoksa yapilacak is yok.
    private func canImport(_ review: TimecardImportReview) -> Bool {
        !selected(review).isEmpty || !removalIDs(review).isEmpty
    }

    @ViewBuilder private func comparisonSection(_ title: LocalizedStringKey, items: [ImportComparisonItem],
                                                selectable: Bool) -> some View {
        if !items.isEmpty {
            Section {
                ForEach(items) { item in
                    if selectable {
                        selectableRow(item)
                    } else {
                        TimecardImportItemRow(item: item)
                    }
                }
            } header: {
                HStack {
                    Text(title)
                    Spacer()
                    if selectable {
                        let ids = Set(items.map(\.id))
                        let allOn = ids.isDisjoint(with: excluded)
                        Button(allOn ? "None" : "All") {
                            if allOn { excluded.formUnion(ids) } else { excluded.subtract(ids) }
                            selectionFeedback.send(.selection)
                        }
                        .font(.caption.weight(.semibold))
                        .textCase(nil)
                    }
                }
            }
            .listRowBackground(palette.surface)
        }
    }

    #if os(macOS)
    private static let rowAlignment = VerticalAlignment.firstTextBaseline
    #else
    private static let rowAlignment = VerticalAlignment.top
    #endif

    private func selectableRow(_ item: ImportComparisonItem) -> some View {
        let isOn = !excluded.contains(item.id)
        return Button {
            if isOn { excluded.insert(item.id) } else { excluded.remove(item.id) }
            selectionFeedback.send(.selection)
        } label: {
            HStack(alignment: Self.rowAlignment, spacing: 12) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isOn ? palette.accent : .secondary)
                    .contentTransition(.symbolEffect(.replace))
                TimecardImportItemRow(item: item)
                    .opacity(isOn ? 1 : 0.5)
                    .animation(.easeOut(duration: 0.18), value: isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).macHoverFeedback()
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(isOn ? "Will be imported. Double tap to leave it out." : "Left out. Double tap to import it.")
    }

    private func reviewText() {
        isEditingText = false
        do {
            let parsed = try PastedTextImporter.parse(text, hourlyRate: store.hourlyRate)
            excluded = []
            // Kopyalanan sayfa donemin tamami olmayabilir; yalnizca kopyalanan gunler esas alinir.
            scope = .daysInFile
            prepareReview(parsed, sourceTitle: String(localized: "Pasted timecards", bundle: .app),
                          approvedDuration: PastedTextImporter.approvedSummaryDuration(in: text))
        } catch {
            errorMessage = error.localizedDescription
            Haptics.play(.validationFailed)
        }
    }

    private func readFile(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let granted = url.startAccessingSecurityScopedResource()
            defer { if granted { url.stopAccessingSecurityScopedResource() } }
            let parsed = try CSVImporter.parse(data: Data(contentsOf: url), hourlyRate: store.hourlyRate)
            excluded = []
            // Dokum ilk gunden son gune kadar donemin tamamidir.
            scope = .wholeRange
            prepareReview(parsed, sourceTitle: url.lastPathComponent)
        } catch {
            errorMessage = error.localizedDescription
            Haptics.play(.validationFailed)
        }
    }

    private func prepareReview(_ parsed: TimecardParseResult, sourceTitle: String, approvedDuration: TimeInterval? = nil) {
        let summary = store.compareImportedSessions(parsed.sessions, scope: scope, fileIsReference: true)
        let review = TimecardImportReview(parsed: parsed, summary: summary,
                                         sourceTitle: sourceTitle, approvedDuration: approvedDuration)
        if !review.allowsDeletions {
            leftoverAction = .keep
            chosenLeftovers = []
        }
        phase = .review(review)
        errorMessage = nil
        reviewNotice = nil
    }

    /// Kapsam degisince artik listesi bastan hesaplanir. Secili satirlar
    /// korunur; yeni kapsamda kalmayanlar `removalIDs` icinde elenir.
    private func rebuildReview() {
        guard case .review(let review) = phase else { return }
        prepareReview(review.parsed, sourceTitle: review.sourceTitle,
                      approvedDuration: review.approvedDuration)
    }

    private func validateReview(_ review: TimecardImportReview) -> Bool {
        guard review.summary.isCurrent(for: store.data.sessions) else {
            showsDeleteConfirmation = false
            chosenLeftovers = []
            leftoverAction = .keep
            rebuildReview()
            reviewNotice = String(localized: "Entries changed. Review the updated import again.", bundle: .app)
            return false
        }
        return true
    }

    private func requestConfirmation(_ review: TimecardImportReview) {
        guard validateReview(review) else { return }
        if removalIDs(review).isEmpty { confirm(review) }
        else { showsDeleteConfirmation = true }
    }

    private func confirm(_ review: TimecardImportReview) {
        guard case .review = phase, validateReview(review) else { return }
        let ids = removalIDs(review)
        let removing = review.leftovers.filter { ids.contains($0.id) }
        guard store.importSessions(selected(review), removing: removing) else {
            Haptics.play(.validationFailed)
            phase = .result(store.statusMessage ?? String(localized: "Could not import entries.", bundle: .app))
            return
        }
        Haptics.play(.importFinished)
        chosenLeftovers = []
        excluded = []
        leftoverAction = .deleteAll
        // Ortak mesaj sonraki islemlerle degisebilir; bu islemin sonucunu sakla.
        phase = .result(store.statusMessage ?? String(localized: "Import finished.", bundle: .app))
    }
}

/// Mac'te etiket solda, secenekler satirin sonunda; etiketsiz iki denetim
/// farkli genislikte sola yasliydi.
private struct ImportChoiceStyle: ViewModifier {
    func body(content: Content) -> some View {
        #if os(macOS)
        content.pickerStyle(.segmented)
        #else
        content.pickerStyle(.segmented).labelsHidden()
        #endif
    }
}

private struct TimecardImportItemRow: View {
    let item: ImportComparisonItem

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(SessionDisplay.timecardEntry)
                .font(.headline)
            if let old = item.localMatch {
                #if os(macOS)
                // Genis sayfada eski ve yeni saatler yan yana karsilastirilir.
                HStack(alignment: .top, spacing: 16) {
                    times("Existing Clockin entry", session: old)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    times("Incoming correction", session: item.session)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                #else
                times("Existing Clockin entry", session: old)
                times("Incoming correction", session: item.session)
                #endif
            } else {
                times(item.kind == .duplicate ? "Skipped duplicate" : "New entry", session: item.session)
            }
            if !SessionDisplay.note(item.session).isEmpty {
                Text(SessionDisplay.note(item.session))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private func times(_ title: LocalizedStringKey, session: WorkSession) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.subheadline.weight(.semibold))
            Text("Start: \(session.start.formatted(Date.FormatStyle(date: .abbreviated, time: .standard, locale: AppLanguage.formatLocale)))")
            Text("End: \(session.end.formatted(Date.FormatStyle(date: .abbreviated, time: .standard, locale: AppLanguage.formatLocale)))")
            Text("Duration: \(DurationText.clock(session.duration))")
                .monospacedDigit()
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}
