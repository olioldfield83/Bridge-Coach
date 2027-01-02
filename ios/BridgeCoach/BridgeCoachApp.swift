import SwiftUI
import UIKit
import BridgeCore

@main
struct BridgeFluentApp: App {
    @StateObject private var learning = LearningStore()

    var body: some Scene {
        WindowGroup {
            HomeView().environmentObject(learning)
        }
    }
}

private let felt = Color(red: 0.025, green: 0.26, blue: 0.21)
private let paper = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark
        ? UIColor(red: 0.11, green: 0.14, blue: 0.16, alpha: 1)
        : UIColor(red: 1, green: 0.99, blue: 0.95, alpha: 1)
})
private let ruby = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark
        ? UIColor(red: 1, green: 0.5, blue: 0.56, alpha: 1)
        : UIColor(red: 0.72, green: 0.035, blue: 0.13, alpha: 1)
})
private let gold = Color(red: 1, green: 0.85, blue: 0.55)

private enum Appearance: String, CaseIterable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    var style: UIUserInterfaceStyle {
        switch self {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }
}

// Set the style on this scene's window so already presented sheets change too.
private struct WindowAppearance: UIViewRepresentable {
    let style: UIUserInterfaceStyle

    final class ObserverView: UIView {
        var style: UIUserInterfaceStyle = .unspecified {
            didSet { applyStyle() }
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            applyStyle()
        }

        private func applyStyle() {
            guard let window, window.overrideUserInterfaceStyle != style else { return }
            window.overrideUserInterfaceStyle = style
        }
    }

    func makeUIView(context: Context) -> ObserverView {
        ObserverView(frame: .zero)
    }

    func updateUIView(_ view: ObserverView, context: Context) {
        view.style = style
    }
}

private extension Lesson.Topic {
    var icon: String {
        switch self {
        case .opening: "bubble.left.and.bubble.right"
        case .lead: "arrow.up.right"
        case .declarer: "hand.tap"
        }
    }
}

@MainActor
private final class LearningStore: ObservableObject {
    @Published var data = LearningProgress.load(from: .standard) {
        didSet { data.save(to: .standard) }
    }

    func add(_ result: PracticeResult?) {
        if let result { data.add(result) }
    }
}

private struct PersonalisedPracticeButton: View {
    @State private var presented = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button { presented = true } label: {
            Label("Personalised practice", systemImage: "target")
                .font(.headline).frame(minHeight: 44)
        }
        .sheet(isPresented: $presented) {
            PersonalisedPracticeView().tint(scheme == .dark ? Color.mint : felt)
        }
    }
}

private struct FocusHand {
    let number: Int
    let total: Int
    let record: (PracticeResult) -> Void
    let advance: () -> Void

    var label: String { "Hand \(number) of \(total)" }
    var next: String { number == total ? "See results" : "Next hand" }
}

private struct PersonalisedPracticeView: View {
    @EnvironmentObject private var learning: LearningStore
    @Environment(\.dismiss) private var dismiss
    @State private var session: PersonalisedSession?

    var body: some View {
        if let active = session, let area = active.current {
            trainer(area, controls: controls(for: active))
                .id(active.index)
        } else {
            NavigationStack {
                List {
                    if let finished = session {
                        summary(finished)
                    } else {
                        preview(PracticePlan(progress: learning.data))
                    }
                }
                .navigationTitle("Personalised practice")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Done") { dismiss() } }
            }
        }
    }

    @ViewBuilder private func preview(_ plan: PracticePlan) -> some View {
        Section("Your next six hands") {
            switch plan.basis {
            case .accuracy:
                Text("These topics have your lowest first-choice accuracy among bidding and lead trainers with at least five hands each.")
            case .missedLessons:
                Text("We’re using the topics of your missed course questions until practice scores show a clear difference.")
            case .mixed:
                Text("Try six different bidding and lead topics. Once two topics have five hands each and different scores, we’ll focus on the lower scores.")
            }
            ForEach(plan.focus, id: \.self) { area in
                let stats = learning.data.stats(area)
                VStack(alignment: .leading) {
                    Text(area.title).font(.headline)
                    if plan.basis == .accuracy {
                        Text("\(stats.successes) of \(stats.hands) correct").foregroundStyle(.secondary)
                    }
                }
            }
        }
        Section("Practice mix") {
            ForEach(PracticePlan.topics, id: \.self) { area in
                let count = plan.hands.filter { $0 == area }.count
                if count > 0 {
                    LabeledContent(area.title, value: count == 1 ? "1 hand" : "\(count) hands")
                }
            }
        }
        Section {
            Button("Start practice") { session = PersonalisedSession(plan: plan) }
                .font(.headline).frame(minHeight: 44)
        } footer: {
            Text("Your first answer on each hand is saved in My Progress, even if you leave early. Good alternatives count. Retry any hand without changing its score.")
        }
    }

    @ViewBuilder private func summary(_ finished: PersonalisedSession) -> some View {
        Section("Session complete") {
            Text("\(finished.correct) of \(finished.results.count) correct")
                .font(.title2.bold())
            Text("Based on your first answers. Your next session will use your updated results.")
        }
        Section("By topic") {
            ForEach(PracticePlan.topics, id: \.self) { area in
                let results = finished.results.filter { $0.area == area }
                if !results.isEmpty {
                    let correct = results.filter { $0.success }.count
                    LabeledContent(area.title, value: "\(correct) of \(results.count)")
                }
            }
        }
        Button("Plan another session") { session = nil }
    }

    private func controls(for active: PersonalisedSession) -> FocusHand {
        let position = active.index
        return FocusHand(number: position + 1, total: active.plan.hands.count, record: { result in
            if session?.record(result, at: position) == true { learning.add(result) }
        }, advance: {
            session?.advance(from: position)
        })
    }

    @ViewBuilder private func trainer(_ area: PracticeArea, controls: FocusHand) -> some View {
        switch area {
        case .opening: BidPracticeView<OpeningPractice>(focusHand: controls)
        case .response: BidPracticeView<ResponsePractice>(focusHand: controls)
        case .rebid: BidPracticeView<RebidPractice>(focusHand: controls)
        case .competition: BidPracticeView<CompetitivePractice>(focusHand: controls)
        case .takeout: BidPracticeView<TakeoutPractice>(focusHand: controls)
        case .lead: LeadTrainer(focusHand: controls)
        case .advanced: BidPracticeView<AdvancedPractice>(focusHand: controls)
        case .auction, .declarer, .defence: EmptyView()
        }
    }
}

private struct ProgressDashboard: View {
    @EnvironmentObject private var learning: LearningStore
    @Environment(\.dismiss) private var dismiss
    @State private var confirmReset = false
    @State private var review: [CourseExercise] = []
    @State private var showReview = false

    private var data: LearningProgress { learning.data }

    var body: some View {
        NavigationStack {
            List {
                Section("Acol course") {
                    let answered = data.course.responses.count
                    let missed = data.course.missed
                    ProgressView(value: Double(answered), total: Double(CourseUnit.exercisesCount)) {
                        Text("\(answered) of \(CourseUnit.exercisesCount) answered")
                    }
                    Text("\(answered - missed.count) correct · \(missed.count) to review")
                    if !missed.isEmpty {
                        Button("Review missed questions") {
                            review = missed
                            showReview = true
                        }
                    }
                    DisclosureGroup("Lesson breakdown") {
                        ForEach(CourseUnit.all) { unit in
                            let count = data.course.answered(in: unit)
                            let errors = unit.exercises.filter { data.course.needsReview($0) }.count
                            VStack(alignment: .leading, spacing: 3) {
                                Text(unit.title)
                                Text("\(count) answered · \(count - errors) correct · \(errors) to review")
                                    .font(.caption).foregroundStyle(.secondary)
                            }.accessibilityElement(children: .combine)
                        }
                    }
                    Text("Starter topics answered · \(data.session.answered.count) of \(Lesson.samples.count)")
                        .font(.subheadline)
                }
                Section("Practice hands") {
                    Text("\(data.hands) hands recorded").font(.title2.bold())
                    if data.hands == 0 {
                        Text("Answer a random practice hand or finish a guided auction or contract to see your results.")
                    }
                    ForEach(PracticeArea.allCases, id: \.self) { area in
                        areaRow(area)
                    }
                    DisclosureGroup("How results are counted") {
                        Text("Each random hand counts once. Your first choice counts, including accepted alternatives. A guided auction counts when completed and needs a good first call at every South decision. Free auctions and skipped hands are excluded.")
                        Text("Declarer and defence results use the first completed play of a deal. Defeat the contract to succeed in defence. Replays do not add hands. Course questions use your latest answer and are separate from practice hands.")
                    }
                }
                Section("Where to focus") {
                    PersonalisedPracticeButton()
                    if let comparison = data.comparison {
                        Text("Strongest · " + comparison.strongest.map(\.title).joined(separator: ", "))
                        Text("Practise next · " + comparison.practise.map(\.title).joined(separator: ", "))
                    } else {
                        Text("Complete five hands in each of two bidding or lead trainers. A comparison appears when their accuracy differs.")
                    }
                    Text("Compares single decisions with at least five hands per topic.").font(.footnote).foregroundStyle(.secondary)
                }
                if !data.recent.isEmpty {
                    Section("Recent practice · last \(data.recent.count)") {
                        ForEach(data.recent.indices, id: \.self) { index in
                            let item = data.recent[index]
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.area.title).font(.headline)
                                Text(resultLabel(item))
                                Text(item.date.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption).foregroundStyle(.secondary)
                            }.accessibilityElement(children: .combine)
                        }
                    }
                }
                Section {
                    Button("Reset all learning progress", role: .destructive) { confirmReset = true }
                } footer: {
                    Text("Saved on this device. Only the latest 20 practice results are listed. Totals include older hands.")
                }
            }
            .navigationTitle("My Progress")
            .toolbar { Button("Done") { dismiss() } }
            .navigationDestination(isPresented: $showReview) {
                if !review.isEmpty {
                    CourseRound(unit: nil, questions: review, progress: $learning.data.course)
                }
            }
            .confirmationDialog("Delete all learning progress?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Delete all learning progress", role: .destructive) { learning.data = LearningProgress() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This clears course answers, starter progress, statistics and history on this device. Your appearance setting stays the same.")
            }
        }
    }

    private func areaRow(_ area: PracticeArea) -> some View {
        let stats = data.stats(area)
        return VStack(alignment: .leading, spacing: 5) {
            Text(area.title).font(.headline)
            if let rate = stats.rate {
                let percentage = rate.formatted(.percent.precision(.fractionLength(0)))
                if area == .defence {
                    Text("\(stats.successes) of \(stats.hands) contracts defeated · \(percentage)")
                } else if area == .declarer {
                    Text("\(stats.successes) made · \(stats.hands - stats.successes) down · \(percentage) made")
                } else {
                    Text("\(stats.successes) of \(stats.hands) correct · \(percentage)")
                }
                ProgressView(value: rate).accessibilityHidden(true)
            } else {
                Text("No hands yet").foregroundStyle(.secondary)
            }
        }.accessibilityElement(children: .combine)
    }

    private func resultLabel(_ result: PracticeResult) -> String {
        if let contract = result.contract {
            if result.area == .defence { return contract + (result.success ? " · Defeated" : " · South made it") }
            return contract + (result.success ? " · Made" : " · Down")
        }
        return result.success ? "Correct" : "Needs practice"
    }
}

private struct AcolReferenceButton: View {
    @State private var presented = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button { presented = true } label: {
            Label("Our Acol System", systemImage: "books.vertical")
                .font(.headline).frame(minHeight: 44)
        }
        .sheet(isPresented: $presented) {
            AcolReferenceView().tint(scheme == .dark ? Color.mint : felt)
        }
    }
}

private struct AcolReferenceView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        let matches = AcolReference.search(query)
        NavigationStack {
            List {
                if query.isEmpty {
                    Section {
                        Text("Four-card majors · 12–14 no trump · No transfers").font(.headline)
                        Text("These are BridgeFluent’s partnership agreements. Other Acol partnerships may choose different ranges.")
                            .foregroundStyle(.secondary)
                    }
                }
                ForEach(AcolReference.Group.allCases, id: \.self) { group in
                    let topics = matches.filter { $0.group == group }
                    if !topics.isEmpty {
                        Section(group.rawValue) {
                            ForEach(topics) { topic in
                                NavigationLink {
                                    AcolTopicView(topic: topic)
                                } label: {
                                    Text(topic.title).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }
            }
            .overlay {
                if matches.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .navigationTitle("Our Acol System")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Try 2NT, doubles or RKCB")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}

private struct AcolTopicView: View {
    let topic: AcolReference

    var body: some View {
        List {
            Section {
                Text(topic.title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                bridgeText(topic.guide)
            }
            ForEach(topic.notes.indices, id: \.self) { index in
                let note = topic.notes[index]
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        bridgeText(note.heading).font(.headline).accessibilityAddTraits(.isHeader)
                        bridgeText(note.text)
                    }.padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("Lesson \(topic.id)")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func bridgeText(_ value: String) -> some View {
        var styled = AttributedString()
        var start = value.startIndex
        for index in value.indices where value[index] == "♥" || value[index] == "♦" {
            styled.append(AttributedString(String(value[start..<index])))
            var suit = AttributedString(String(value[index]))
            suit.foregroundColor = ruby
            styled.append(suit)
            start = value.index(after: index)
        }
        styled.append(AttributedString(String(value[start...])))
        let spoken = value.replacingOccurrences(of: "♠", with: " spades ")
            .replacingOccurrences(of: "♥", with: " hearts ")
            .replacingOccurrences(of: "♦", with: " diamonds ")
            .replacingOccurrences(of: "♣", with: " clubs ")
            .replacingOccurrences(of: "NT", with: " no trumps ")
        return Text(styled).accessibilityLabel(Text(spoken))
    }
}

private struct HomeView: View {
    @EnvironmentObject private var learning: LearningStore
    @State private var showingProgress = false
    @State private var selection: Lesson.Topic?
    private var session: PracticeSession { learning.data.session }
    @State private var settings = false
    @State private var showingDeal = false
    private var course: CourseProgress { learning.data.course }
    @State private var showingTable = false
    @State private var showingLeads = false
    @State private var showingCourse = false
    @State private var practisingBids = false
    @State private var practisingResponses = false
    @State private var practisingRebids = false
    @State private var practisingAdvanced = false
    @State private var practisingAuctions = false
    @State private var takeoutMode: TakeoutPractice.Mode?
    @State private var practisingCompetition = false
    @AppStorage("appearance") private var appearance = Appearance.system
    @Environment(\.colorScheme) private var scheme

    private var progress: String {
        "\(session.answered.count) of \(Lesson.samples.count) answered this session"
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section {
                    Button { showingDeal = true } label: {
                        DealBanner()
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                Section {
                    Button { showingProgress = true } label: {
                        Label("My Progress", systemImage: "chart.bar.fill")
                            .font(.headline).frame(minHeight: 44)
                    }
                    PersonalisedPracticeButton()
                    Button { showingCourse = true } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "book.fill").font(.title3).frame(width: 32)
                            VStack(alignment: .leading, spacing: 5) {
                                Text("Acol course").font(.headline)
                                Text("\(CourseUnit.all.count) lessons · \(course.responses.count) of \(CourseUnit.exercisesCount) answered")
                                    .font(.subheadline)
                                ProgressView(value: Double(course.responses.count),
                                             total: Double(CourseUnit.exercisesCount)).accessibilityHidden(true)
                            }
                        }.padding(.vertical, 6)
                    }
                    AcolReferenceButton()
                }
                Section {
                    Button {
                        practisingBids = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "bubble.left.and.bubble.right")
                                .font(.title3).frame(width: 32)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Opening bid practice").font(.headline)
                                Text("Unlimited hands with feedback").font(.subheadline)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    Button {
                        practisingResponses = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "arrowshape.turn.up.left")
                                .font(.title3).frame(width: 32)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Respond to partner").font(.headline)
                                Text("Practise your first response").font(.subheadline)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    Button {
                        practisingRebids = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.title3).frame(width: 32)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Opener’s rebid").font(.headline)
                                Text("Choose your second bid").font(.subheadline)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    Button {
                        practisingCompetition = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "arrow.left.arrow.right")
                                .font(.title3).frame(width: 32)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Competitive bidding").font(.headline)
                                Text("Overcall or respond after interference").font(.subheadline)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    Menu {
                        ForEach(TakeoutPractice.Mode.allCases) { mode in
                            Button(mode.rawValue) { takeoutMode = mode }
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "xmark.circle")
                                .font(.title3).frame(width: 32)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Takeout doubles").font(.headline)
                                Text("Double, respond, rebid or defend for penalties").font(.subheadline)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    Button { practisingAdvanced = true } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "graduationcap.fill").font(.title3).frame(width: 32)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Advanced bidding").font(.headline)
                                Text("Stayman, negative doubles, fourth suit and slams").font(.subheadline)
                            }
                        }.padding(.vertical, 6)
                    }
                    Button {
                        practisingAuctions = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "rectangle.grid.2x2")
                                .font(.title3).frame(width: 32)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Full auctions and play").font(.headline)
                                Text("Bid, play the contract and review your score").font(.subheadline)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }
                Section("Card play") {
                    Button { showingTable = true } label: {
                        Label("Declarer play", systemImage: "suit.spade.fill")
                            .frame(minHeight: 44)
                    }
                    NavigationLink {
                        TechniquePractice()
                    } label: {
                        Label("Declarer techniques", systemImage: "lightbulb")
                            .frame(minHeight: 44)
                    }
                    NavigationLink {
                        DefenceTrainer()
                    } label: {
                        Label("Defence trainer", systemImage: "shield")
                            .frame(minHeight: 44)
                    }
                    Button { showingLeads = true } label: {
                        Label("Opening lead practice", systemImage: "arrow.up.right")
                            .frame(minHeight: 44)
                    }
                }
                Section {
                    ForEach(Lesson.samples) { lesson in
                        NavigationLink(value: lesson.topic) {
                            topicRow(lesson)
                        }
                    }
                } header: {
                    Text("Guided practice")
                } footer: {
                    VStack(alignment: .leading, spacing: 8) {
                        ProgressView(value: Double(session.answered.count),
                                     total: Double(Lesson.samples.count))
                            .accessibilityHidden(true)
                        Text(progress)
                        if session.nextLesson == nil {
                            Button("Start a new session", action: restart)
                                .frame(minHeight: 44)
                        }
                    }
                    .padding(.top, 8)
                }
            }
            .navigationTitle("BridgeFluent")
            .toolbar {
                Button("Settings", systemImage: "gearshape") { settings = true }
            }
        } detail: {
            if let lesson = Lesson.samples.first(where: { $0.topic == selection }) {
                ExerciseView(lesson: lesson, session: $learning.data.session, selection: $selection)
                    .id(lesson.id)
            } else {
                welcome
            }
        }
        .background(WindowAppearance(style: appearance.style).allowsHitTesting(false))
        .tint(scheme == .dark ? Color.mint : felt)
        .sheet(isPresented: $showingDeal) {
            DealView().tint(scheme == .dark ? Color.mint : felt)
        }
        .sheet(isPresented: $showingProgress) {
            ProgressDashboard().tint(scheme == .dark ? Color.mint : felt)
        }
        .sheet(isPresented: $showingCourse) {
            CourseView(progress: $learning.data.course).tint(scheme == .dark ? Color.mint : felt)
        }
        .sheet(isPresented: $practisingBids) {
            BidPracticeView<OpeningPractice>().tint(scheme == .dark ? Color.mint : felt)
        }
        .sheet(isPresented: $practisingResponses) {
            BidPracticeView<ResponsePractice>().tint(scheme == .dark ? Color.mint : felt)
        }
        .sheet(isPresented: $practisingRebids) {
            BidPracticeView<RebidPractice>().tint(scheme == .dark ? Color.mint : felt)
        }
        .sheet(isPresented: $practisingCompetition) {
            BidPracticeView<CompetitivePractice>().tint(scheme == .dark ? Color.mint : felt)
        }
        .sheet(item: $takeoutMode) { mode in
            BidPracticeView<TakeoutPractice>(deal: { TakeoutPractice.deal(mode: mode) })
                .tint(scheme == .dark ? Color.mint : felt)
        }
        .sheet(isPresented: $practisingAdvanced) {
            BidPracticeView<AdvancedPractice>().tint(scheme == .dark ? Color.mint : felt)
        }
        .sheet(isPresented: $practisingAuctions) {
            FullAuctionView().tint(scheme == .dark ? Color.mint : felt)
        }
        .sheet(isPresented: $showingLeads) {
            LeadTrainer().tint(scheme == .dark ? Color.mint : felt)
        }
        .sheet(isPresented: $showingTable) {
            DeclarerTrainer().tint(scheme == .dark ? Color.mint : felt)
        }
        .sheet(isPresented: $settings) {
            NavigationStack {
                Form {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(Appearance.allCases, id: \.self) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.inline)
                    Section {
                        Text("BridgeFluent").font(.title2.bold())
                        Text("Play smarter. Bid with confidence.").foregroundStyle(.secondary)
                    }
                    Section("Privacy") {
                        Text("BridgeFluent saves your appearance, starter progress, course answers, practice totals and the latest 20 dated results on this device. Deals and individual card plays stay in memory. Clear learning data in My Progress.")
                        Text("The app works offline. It has no accounts, adverts, analytics or tracking and sends no data to us or other companies.")
                    }
                    Section("Practice agreements") {
                        Text("British Acol • Four-card majors • 12–14 no trump")
                    }
                }
                .navigationTitle("Settings")
                .toolbar { Button("Done") { settings = false } }
            }
        }
    }

    private func restart() {
        learning.data.session = PracticeSession()
        selection = nil
    }

    private func topicRow(_ lesson: Lesson) -> some View {
        let answered = session.answered.contains(lesson.topic)
        return HStack(spacing: 12) {
            Image(systemName: answered ? "checkmark.circle.fill" : lesson.topic.icon)
                .font(.title3)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(lesson.topic.rawValue).font(.headline)
                Text(lesson.title).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
        .accessibilityValue(answered ? "Answered" : "Unanswered")
    }

    private var welcome: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("BridgeFluent").font(.title.bold()).foregroundStyle(scheme == .dark ? Color.mint : felt)
                Text("Play smarter. Bid with confidence.").font(.headline)
                Text(session.nextLesson == nil ? "Session complete" : "Your practice table")
                    .font(.system(.largeTitle, design: .serif, weight: .bold))
                Text(progress)
                if let next = session.nextLesson {
                    Text("Choose a topic or start with the next question. You’ll see the reasoning after you answer.")
                    Button {
                        selection = next.topic
                    } label: {
                        Label(next.title, systemImage: "arrow.right.circle.fill")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent).tint(felt).foregroundStyle(.white)
                } else {
                    Button("Start a new session", action: restart).buttonStyle(.bordered)
                }
                Divider()
                Text("Practice agreements").font(.headline)
                Text("Four-card majors and a 12–14 point opening no trump.")
            }
            .padding(24)
            .frame(maxWidth: 540, alignment: .leading)
        }
    }
}

private struct DealBanner: View {
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 10) {
                Text("BRITISH ACOL").font(.caption.bold()).tracking(1.5).foregroundStyle(gold)
                Text("Deal a hand").font(.system(.title2, design: .serif, weight: .bold))
                Text("Count your points and check the shape.").font(.subheadline)
                Image(systemName: "arrow.right.circle.fill").font(.title2).foregroundStyle(gold)
            }
            .foregroundStyle(.white)
            Spacer(minLength: 0)
            if size < .xxLarge {
                ZStack {
                    ace("♠", ink: .primary).rotationEffect(.degrees(-15)).offset(x: -10, y: -6)
                    ace("♥", ink: ruby).rotationEffect(.degrees(12)).offset(x: 9, y: 7)
                }
                .frame(width: 78)
                .accessibilityHidden(true)
            }
        }
        .padding(18)
        .background(LinearGradient(colors: [felt, Color(red: 0.04, green: 0.36, blue: 0.3)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 20))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Deal a hand")
        .accessibilityHint("Count your points and check the shape of a random hand.")
    }

    private func ace(_ suit: String, ink: Color) -> some View {
        VStack(spacing: 0) {
            Text("A").font(.system(size: 17, weight: .bold, design: .serif))
            Text(suit).font(.system(size: 26))
        }
        .foregroundStyle(ink)
        .frame(width: 46, height: 68)
        .background(paper, in: RoundedRectangle(cornerRadius: 6))
        .shadow(color: .black.opacity(0.24), radius: 3, y: 2)
    }
}

private struct ExerciseView: View {
    @State private var attempt: Attempt
    @Binding var session: PracticeSession
    @Binding var selection: Lesson.Topic?
    @AccessibilityFocusState private var readingFeedback: Bool
    @Environment(\.dynamicTypeSize) private var size

    init(lesson: Lesson, session: Binding<PracticeSession>, selection: Binding<Lesson.Topic?>) {
        _attempt = State(initialValue: Attempt(lesson))
        _session = session
        _selection = selection
    }

    private var lesson: Lesson { attempt.lesson }

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(lesson.title)
                        .font(.system(.title, design: .serif, weight: .bold))
                        .accessibilityAddTraits(.isHeader)
                    Text(lesson.situation)
                    HoldingView(
                        title: lesson.topic == .lead ? "West · Your hand" : "South · Starting hand",
                        holding: lesson.holding
                    )
                    Text(lesson.question).font(.headline).accessibilityAddTraits(.isHeader)
                    answers
                    if let answer = attempt.answer,
                       let best = lesson.choices.first(where: { $0.recommended }) {
                        feedback(answer, best: best, scroll: scroll)
                            .id("feedback")
                            .onAppear {
                                scroll.scrollTo("feedback", anchor: .top)
                                readingFeedback = true
                            }
                    }
                }
                .padding().frame(maxWidth: 620).id("start")
            }
            .background(Color(uiColor: .systemGroupedBackground))
        }
        .navigationTitle(lesson.topic.rawValue)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var answers: some View {
        let columns = size >= .xxLarge ? 1 : 3
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: columns), spacing: 10) {
            ForEach(lesson.choices.indices, id: \.self) { index in
                let choice = lesson.choices[index]
                let selected = attempt.answer?.text == choice.text
                let red = choice.text.contains("♥") || choice.text.contains("♦")
                Button {
                    attempt.select(index)
                    session.record(attempt)
                } label: {
                    Text(choice.text)
                        .font(.title3.bold())
                        .foregroundStyle(red ? ruby : Color.primary)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(paper, in: RoundedRectangle(cornerRadius: 12))
                        .overlay {
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(selected ? Color.primary : Color.gray, lineWidth: selected ? 4 : 1)
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(spoken(choice.text))
                .accessibilityAddTraits(selected ? .isSelected : [])
                .disabled(attempt.answer != nil)
            }
        }
    }

    private func feedback(_ answer: Lesson.Choice, best: Lesson.Choice,
                          scroll: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(answer.recommended ? "Well played" : "Review your choice",
                  systemImage: answer.recommended ? "checkmark.circle.fill" : "lightbulb.fill")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($readingFeedback)
            Text("You chose " + spoken(answer.text) + ".")
            Text(answer.explanation)
            if !answer.recommended {
                Divider()
                Text("Recommended · " + spoken(best.text)).font(.headline)
                Text(best.explanation)
            }
            if let next = session.nextLesson {
                Button {
                    selection = next.topic
                } label: {
                    Label("Next · \(next.topic.rawValue)", systemImage: "arrow.right")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent).tint(felt).foregroundStyle(.white)
            } else {
                Text("All topics answered this session.").font(.headline)
                Button("Back to practice") { selection = nil }
                    .buttonStyle(.borderedProminent).tint(felt).foregroundStyle(.white).controlSize(.large)
            }
            Button {
                attempt = Attempt(lesson)
                scroll.scrollTo("start", anchor: .top)
            } label: {
                Label("Try again", systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
        }
        .padding().frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 16))
    }

    private func spoken(_ choice: String) -> String {
        switch choice {
        case "1♠": return "one spade"
        case "1NT": return "one no trump"
        case "Pass": return "pass"
        default:
            guard let suit = Suit.allCases.first(where: { choice.hasSuffix($0.symbol) }) else {
                return choice
            }
            return rankName(String(choice.dropLast())) + " of " + suit.name.lowercased()
        }
    }
}

private func rankName(_ rank: String) -> String {
    ["A": "ace", "K": "king", "Q": "queen", "J": "jack", "T": "ten"][rank] ?? rank
}

private struct HoldingView: View {
    let title: String
    let holding: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline).foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Suit.allCases, id: \.self) { suit in
                    if suit != .spades { Divider() }
                    let ranks = holding[suit.rawValue].map { String($0) }
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(suit.symbol).foregroundStyle(suit.ink)
                        Text(ranks.isEmpty ? "—" : ranks.map { $0 == "T" ? "10" : $0 }.joined(separator: "  "))
                            .foregroundStyle(Color.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.system(.title2, design: .serif, weight: .semibold))
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(suit.name + ", " + (ranks.isEmpty ? "void" : ranks.map(rankName).joined(separator: ", ")))
                }
            }
            .padding(.horizontal, 14)
            .background(paper, in: RoundedRectangle(cornerRadius: 12))
        }
        .padding().background(felt, in: RoundedRectangle(cornerRadius: 20))
    }
}

private extension Seat {
    var name: String {
        switch self {
        case .north: "North"
        case .east: "East"
        case .south: "South"
        case .west: "West"
        }
    }
}

private struct DealView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var board = Deal.random()
    @State private var seat = Seat.south
    @State private var number = 1
    @State private var showEvaluation = false

    @Environment(\.dynamicTypeSize) private var size

    private var seatPicker: some View {
        Picker("View hand", selection: $seat) {
            ForEach(Seat.allCases, id: \.self) { position in
                Text(position.name).tag(position)
            }
        }
        .onChange(of: seat) { showEvaluation = false }
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Deal \(number) · \(board.dealer.name) deals")
                            .font(.system(.title2, design: .serif, weight: .bold))
                            .accessibilityAddTraits(.isHeader)
                            .id("deal")
                        Text("Count the high card points in each hand. Switch seats to see the same deal from another position.")
                            .font(.subheadline)
                        if size >= .xxLarge {
                            seatPicker.pickerStyle(.menu).frame(minHeight: 44)
                        } else {
                            seatPicker.pickerStyle(.segmented)
                        }
                        HoldingView(
                            title: seat.name,
                            holding: Suit.allCases.map { suit in
                                board[seat].ranks(in: suit).map(\.symbol).joined()
                            }
                        )
                        Button {
                            showEvaluation.toggle()
                        } label: {
                            Label(showEvaluation ? "Hide evaluation" : "Check my count",
                                  systemImage: showEvaluation ? "eye.slash" : "sum")
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.borderedProminent).tint(felt).foregroundStyle(.white)
                        if showEvaluation {
                            EvaluationView(value: HandEvaluation(board[seat]))
                                .id("count")
                                .onAppear {
                                    scroll.scrollTo("count", anchor: .top)
                                }
                        }
                        Button {
                            showEvaluation = false
                            board = Deal.random(dealer: board.dealer.next)
                            number += 1
                            scroll.scrollTo("deal", anchor: .top)
                        } label: {
                            Label("New deal", systemImage: "shuffle")
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding().frame(maxWidth: 620)
                }
                .background(Color(uiColor: .systemGroupedBackground))
            }
            .navigationTitle("Deal a hand")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}

private extension Suit {
    var symbol: String {
        switch self {
        case .spades: "♠"
        case .hearts: "♥"
        case .diamonds: "♦"
        case .clubs: "♣"
        }
    }

    var ink: Color { self == .hearts || self == .diamonds ? ruby : .primary }

    var name: String {
        switch self {
        case .spades: "Spades"
        case .hearts: "Hearts"
        case .diamonds: "Diamonds"
        case .clubs: "Clubs"
        }
    }
}

private struct EvaluationView: View {
    let value: HandEvaluation
    @AccessibilityFocusState private var readingCount: Bool
    @Environment(\.dynamicTypeSize) private var textSize

    private func detail(_ suit: SuitEvaluation) -> String {
        let cards = suit.length == 1 ? "1 card" : "\(suit.length) cards"
        let losers = suit.losers == 1 ? "1 loser" : "\(suit.losers) losers"
        return "\(cards) · \(suit.highCardPoints) HCP · \(losers)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("\(value.highCardPoints) high card points")
                .font(.title2.bold()).accessibilityAddTraits(.isHeader)
                .accessibilityFocused($readingCount)
                .onAppear { readingCount = true }
            Text("Ace 4 · King 3 · Queen 2 · Jack 1")
            Divider()
            Text(value.isBalanced ? "Balanced" : "Unbalanced").font(.headline)
            Text("Longest first · " + value.shape.map { String($0) }.joined(separator: "–"))
            Text("Balanced shapes are 4–3–3–3, 4–4–3–2 and 5–3–3–2.")
                .font(.subheadline).foregroundStyle(.secondary)
            ForEach(value.suits, id: \.suit) { suit in
                let layout = textSize >= .xxLarge
                    ? AnyLayout(VStackLayout(alignment: .leading))
                    : AnyLayout(HStackLayout())
                layout {
                    HStack(spacing: 6) {
                        Text(suit.suit.symbol)
                            .foregroundStyle(suit.suit.ink)
                            .frame(minWidth: 26, minHeight: 26)
                            .background(paper, in: RoundedRectangle(cornerRadius: 5))
                            .accessibilityHidden(true)
                        Text(suit.suit.name).bold()
                    }
                    Text(detail(suit))
                        .frame(maxWidth: .infinity, alignment: textSize >= .xxLarge ? .leading : .trailing)
                }
                .font(.subheadline)
                .accessibilityElement(children: .combine)
            }
            Divider()
            Text(value.meetsRuleOf20 ? "Rule of 20 met" : "Rule of 20 below threshold")
                .font(.headline)
            Text("\(value.highCardPoints) + \(value.shape[0]) + \(value.shape[1]) = \(value.ruleOf20)")
                .font(.title3.monospacedDigit())
            Text("Add your points to the lengths of your two longest suits. With a borderline hand, a total of 20 or more suggests you could open. Suit quality still matters.")
            Divider()
            Text("Losing Trick Count · \(value.losingTrickCount)").font(.headline)
            Text("Use this estimate once you and partner have a trump fit. Count missing aces, kings and queens in each suit. For a doubleton, check only the ace and king. For a singleton, check only the ace. A void counts as zero.")
        }
        .padding()
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

#if DEBUG
#Preview("Practice") {
    HomeView().environmentObject(LearningStore())
}

#Preview("Hand evaluation · dark") {
    DealView().preferredColorScheme(.dark)
}

#Preview("Practice · large text") {
    HomeView().environmentObject(LearningStore()).dynamicTypeSize(.accessibility3)
}
#endif

private protocol PracticeCall: Hashable {
    static var pass: Self { get }
    var title: String { get }
    var spoken: String { get }
}

extension OpeningBid: PracticeCall {}
extension ResponseBid: PracticeCall {}
extension TakeoutCall: PracticeCall {}
extension AuctionCall: PracticeCall {}

private protocol BidRound {
    associatedtype Call: PracticeCall
    static var area: PracticeArea { get }
    static var title: String { get }
    static var question: String { get }
    static var agreements: String { get }
    static func deal() -> Self
    var hand: Hand { get }
    var auction: PracticeAuction { get }
    var vulnerability: Vulnerability { get }
    var choices: [Call] { get }
    var answer: Call? { get }
    var recommended: Call { get }
    var alternative: Call? { get }
    func feedback(for bid: Call) -> String
    mutating func choose(_ bid: Call)
    mutating func retry()
}

private extension BidRound {
    var vulnerability: Vulnerability { .neither }
}

extension OpeningPractice: BidRound {
    fileprivate static var area: PracticeArea { .opening }
    fileprivate static var title: String { "Opening bid practice" }
    fileprivate static var question: String { "What do you open?" }
    fileprivate static var agreements: String {
        "Four-card majors. With 12–14 balanced, open 1NT unless a five-card major contains an ace, king or queen. Open 2NT with 20–22 balanced. For borderline openings, check the Rule of 20 and discount isolated queens and jacks. Two clubs is strong. Weak twos in diamonds, hearts and spades show 5–9 points and a good six-card suit. This drill skips longer pre-empts and some hands needing more judgement."
    }
    fileprivate var auction: PracticeAuction { .opening }
    fileprivate var choices: [OpeningBid] { OpeningBid.choices }
    fileprivate var recommended: OpeningBid { advice.recommended }
    fileprivate var alternative: OpeningBid? { advice.alternative }
    fileprivate func feedback(for bid: OpeningBid) -> String { advice.feedback(for: bid) }
}

extension ResponsePractice: BidRound {
    fileprivate static var area: PracticeArea { .response }
    fileprivate static var title: String { "Respond to partner" }
    fileprivate static var question: String { "What do you respond?" }
    fileprivate static var agreements: String {
        "Four-card majors. Raise a major with four trumps and 6–9, 10–12 or 13–15 points to the two, three or four level. A shortage and good trumps can justify raising one level higher near a boundary. New suits need six points at the one level or ten at the two level. Over 12–14 1NT, invite with 11–12 and bid game with 13–15. Stayman asks about four-card majors. No transfers. Over 20–22 2NT, three clubs is Stayman. Over strong two clubs we always use two diamonds waiting. Other two-level suit openings are weak."
    }
    fileprivate var auction: PracticeAuction { .response(advice.opening) }
    fileprivate var choices: [ResponseBid] { ResponseBid.choices(over: advice.opening) }
    fileprivate var recommended: ResponseBid { advice.recommended }
    fileprivate var alternative: ResponseBid? { advice.alternative }
    fileprivate func feedback(for bid: ResponseBid) -> String { advice.feedback(for: bid) }
}

extension RebidPractice: BidRound {
    fileprivate static var area: PracticeArea { .rebid }
    fileprivate static var title: String { "Opener’s rebid" }
    fileprivate static var question: String { "What do you rebid?" }
    fileprivate static var agreements: String {
        "Four-card majors and a 12–14 no trump. After a change of suit, show a major fit first. After a one-level change, balanced hands rebid 1NT on 15–16, 2NT on 17–18 or 3NT on 19. After a two-level change, 2NT shows 15–16 and 3NT shows 17–19. We use 16 points for a reverse. Stayman shows hearts first with both majors. Weak takeouts are natural. Two diamonds over strong two clubs is waiting."
    }
    fileprivate var auction: PracticeAuction { .rebid(advice.opening, advice.response) }
    fileprivate var choices: [ResponseBid] { advice.choices }
    fileprivate var recommended: ResponseBid { advice.recommended }
    fileprivate var alternative: ResponseBid? { advice.alternative }
    fileprivate func feedback(for bid: ResponseBid) -> String { advice.feedback(for: bid) }
}

extension CompetitivePractice: BidRound {
    fileprivate static var area: PracticeArea { .competition }
    fileprivate static var title: String { "Competitive bidding" }
    fileprivate static var question: String { "What do you call as South?" }
    fileprivate static var agreements: String {
        "Natural overcalls need five or more cards and a sound suit. Start with 8 points at the one level or 10 at the two level. Add one when vulnerable. Suit quality and vulnerability can justify a close alternative. Direct 1NT shows 16–18 balanced with a guard. Weak jump overcalls show 6–9 with six cards at the two level or seven at the three level. With support for partner’s simple overcall, cue bid the opponent’s suit on 10 or more. Doubles are outside this drill."
    }
    fileprivate var auction: PracticeAuction { .competitive(advice.auction) }
    fileprivate var vulnerability: Vulnerability { advice.vulnerability }
    fileprivate var choices: [ResponseBid] { advice.choices }
    fileprivate var recommended: ResponseBid { advice.recommended }
    fileprivate var alternative: ResponseBid? { advice.alternative }
    fileprivate func feedback(for bid: ResponseBid) -> String { advice.feedback(for: bid) }
}

extension TakeoutPractice: BidRound {
    fileprivate static var area: PracticeArea { .takeout }
    fileprivate static var title: String { "Takeout doubles" }
    fileprivate static var question: String { "What do you call as South?" }
    fileprivate static var agreements: String {
        "X means double. Over one of a suit, look for 12+ points, at most two in their suit and three or more in each other suit. Strong hands can double then bid again. After partner doubles and East passes, normally respond even with zero points. Bid your best suit cheaply with 0–8 or jump with 9–12. With a guard and balanced shape use 1NT on 6–9, 2NT on 10–12 or 3NT on 13–15. Weigh a good four-card major against a longer minor. With six strong trumps and extra playing strength, consider game. With 11+ and no clear choice, cue bid their suit. With 13–15 and a single five-card or longer major, bid game. As doubler, remember a forced reply can be very weak. With four-card major support and 16–18, invite opposite a minimum reply or bid game opposite a jump. After two passes, consider a protective double from 9 with ideal shape. Only convert a double to penalties with exceptional trumps. After East bids, a weak hand can pass. We use responsive doubles after a raise. See Our Acol System, lessons 8 and 9."
    }
    fileprivate var auction: PracticeAuction { .takeout(advice.auction) }
    fileprivate var vulnerability: Vulnerability { advice.vulnerability }
    fileprivate var choices: [TakeoutCall] { advice.choices }
    fileprivate var recommended: TakeoutCall { advice.recommended }
    fileprivate var alternative: TakeoutCall? { advice.alternative }
    fileprivate func feedback(for bid: TakeoutCall) -> String { advice.feedback(for: bid) }
}

extension AdvancedPractice: BidRound {
    fileprivate static var area: PracticeArea { .advanced }
    fileprivate static var title: String { "Advanced bidding" }
    fileprivate static var question: String { "Choose your call" }
    fileprivate static var agreements: String {
        "After Stayman, invite on 11–12 and bid game on 13–15. We play natural weak takeouts without transfers. After interference, X is a negative double by responder. The fourth suit asks for more information at the two level and forces to game at the three level. Direct 4NT over 1NT invites slam. With spades agreed we play Roman Key Card Blackwood (1430). A follow-up 5NT asks for specific side kings. See Acol course lessons 13–16."
    }
    fileprivate var auction: PracticeAuction { .advanced(position) }
    fileprivate var alternative: TakeoutCall? { nil }
    fileprivate func feedback(for bid: TakeoutCall) -> String { explanation }
}

private extension Vulnerability {
    var label: String {
        switch self {
        case .neither: "Neither side is vulnerable."
        case .northSouth: "Only your side is vulnerable."
        case .eastWest: "Only the opponents are vulnerable."
        case .both: "Both sides are vulnerable."
        }
    }
}

private enum PracticeAuction {
    case opening
    case response(OpeningBid)
    case rebid(OpeningBid, ResponseBid)
    case competitive(CompetitiveAuction)
    case takeout(TakeoutAuction)
    case advanced(AdvancedPosition)
}

private struct AuctionView: View {
    let auction: PracticeAuction
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        switch auction {
        case .advanced(let position):
            Text(position.prompt).font(.headline)
        case .opening:
            Text("You deal.")
        case .response(let opening):
            row("North opens", bid: opening, pass: "East passes")
        case .takeout(.rebid(let suit, let reply)):
            VStack(alignment: .leading, spacing: 8) {
                Text("Doubler’s rebid").font(.headline)
                row("East opened", bid: OpeningBid.one(suit))
                row("You called", bid: TakeoutCall.double, pass: "West passed")
                row("North replied", bid: reply, pass: "East passed")
            }
        case .takeout(.balancing(let suit)):
            VStack(alignment: .leading, spacing: 8) {
                row("West opened", bid: OpeningBid.one(suit))
                Text("North passed. East passed.").font(.headline)
            }
        case .takeout(.interference(let suit, let east)):
            VStack(alignment: .leading, spacing: 8) {
                row("West opened", bid: OpeningBid.one(suit))
                row("North called", bid: TakeoutCall.double)
                row("East called", bid: east)
            }
        case .takeout(.direct(let suit)):
            row("East opened", bid: OpeningBid.one(suit))
        case .takeout(.afterPartnerDouble(let suit)):
            VStack(alignment: .leading, spacing: 8) {
                row("West opened", bid: OpeningBid.one(suit))
                row("North called", bid: TakeoutCall.double, pass: "East passed")
            }
        case .competitive(let position):
            VStack(alignment: .leading, spacing: 8) {
                switch position {
                case .direct(let suit):
                    row("East opened", bid: OpeningBid.one(suit))
                case .interference(let suit, let overcall):
                    row("North opened", bid: OpeningBid.one(suit))
                    row("East overcalled", bid: OpeningBid.one(overcall))
                case .advance(let suit, let overcall):
                    row("West opened", bid: OpeningBid.one(suit))
                    row("North overcalled", bid: OpeningBid.one(overcall))
                    Text("East passed").foregroundStyle(.secondary)
                }
            }
        case .rebid(let opening, let response):
            VStack(alignment: .leading, spacing: 8) {
                row("You opened", bid: opening, pass: "West passed")
                row("North bid", bid: response, pass: "East passed")
            }
        }
    }

    private func row<Call: PracticeCall>(_ seat: String, bid: Call, pass: String = "") -> some View {
        let red = bid.title.contains("♥") || bid.title.contains("♦")
        let layout = size >= .xxLarge
            ? AnyLayout(VStackLayout(alignment: .leading))
            : AnyLayout(HStackLayout())
        return layout {
            Text(seat)
            Text(bid.title)
                .foregroundStyle(red ? ruby : Color.primary)
                .padding(6)
                .background(paper, in: RoundedRectangle(cornerRadius: 6))
            if !pass.isEmpty { Text(pass).foregroundStyle(.secondary) }
        }
        .font(.headline)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(seat) \(bid.spoken). \(pass).")
    }
}

private struct BidPracticeView<Round: BidRound>: View {
    private let focusHand: FocusHand?

    private let dealNext: () -> Round

    init(focusHand: FocusHand? = nil, deal: @escaping () -> Round = { Round.deal() }) {
        self.focusHand = focusHand
        dealNext = deal
        _exercise = State(initialValue: deal())
    }

    @EnvironmentObject private var learning: LearningStore
    @State private var tracker = HandAttempt()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var size
    @State private var exercise: Round
    @State private var number = 1
    @AccessibilityFocusState private var focus: Focus?

    private enum Focus: Hashable { case hand, feedback }

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text((focusHand?.label ?? "Hand \(number)") + " · You’re South")
                            .font(.system(.title2, design: .serif, weight: .bold))
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityFocused($focus, equals: .hand)
                            .id("start")
                        AuctionView(auction: exercise.auction)
                        Text(exercise.vulnerability.label).font(.subheadline.bold())
                        HoldingView(title: "Your hand", holding: Suit.allCases.map {
                            exercise.hand.ranks(in: $0).map(\.symbol).joined()
                        })
                        Text(Round.question).font(.headline)
                        bids
                        if let answer = exercise.answer {
                            feedback(answer)
                                .id("review")
                                .onAppear {
                                    scroll.scrollTo("review", anchor: .top)
                                    focus = .feedback
                                }
                            Button {
                                exercise.retry()
                                scroll.scrollTo("start", anchor: .top)
                                focus = .hand
                            } label: {
                                Label("Try again", systemImage: "arrow.counterclockwise")
                                    .frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .buttonStyle(.bordered)
                        }
                        if let focusHand {
                            if exercise.answer != nil {
                                Button(focusHand.next, action: focusHand.advance)
                                    .buttonStyle(.borderedProminent).tint(felt).foregroundStyle(.white)
                            }
                        } else {
                            Button {
                                tracker = HandAttempt()
                                exercise = dealNext()
                                number += 1
                                scroll.scrollTo("start", anchor: .top)
                                focus = .hand
                            } label: {
                                Label("Next hand", systemImage: "shuffle")
                                    .frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .buttonStyle(.borderedProminent).tint(felt).foregroundStyle(.white)
                        }
                        DisclosureGroup("Our Acol agreements") {
                            Text(Round.agreements)
                                .font(.subheadline).padding(.vertical, 8)
                            AcolReferenceButton()
                        }
                    }
                    .padding().frame(maxWidth: 620)
                }
                .background(Color(uiColor: .systemGroupedBackground))
            }
            .navigationTitle(Round.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }

    private var bids: some View {
        let count = size.isAccessibilitySize ? 1 : (size >= .xxLarge ? 3 : 5)
        return VStack(spacing: 10) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: count)) {
                ForEach(exercise.choices.filter { $0 != .pass }, id: \.self) { bid in
                    bidButton(bid)
                }
            }
            bidButton(.pass)
        }
    }

    private func bidButton(_ bid: Round.Call) -> some View {
        let red = bid.title.contains("♥") || bid.title.contains("♦")
        let selected = exercise.answer == bid
        return Button {
            exercise.choose(bid)
            let accepted = bid == exercise.recommended || bid == exercise.alternative
            if exercise.answer == bid, let result = tracker.finish(Round.area, success: accepted) {
                if let focusHand { focusHand.record(result) } else { learning.add(result) }
            }
        } label: {
            Text(bid.title)
                .font(.headline)
                .foregroundStyle(red ? ruby : Color.primary)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(paper, in: RoundedRectangle(cornerRadius: 10))
                .overlay {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(selected ? Color.primary : Color.gray, lineWidth: selected ? 3 : 1)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(bid.spoken)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .disabled(exercise.answer != nil)
    }

    private func feedback(_ bid: Round.Call) -> some View {
        let value = HandEvaluation(exercise.hand)
        let heading = bid == exercise.recommended ? "Well bid" :
            (bid == exercise.alternative ? "Good alternative" : "Review your bid")
        return VStack(alignment: .leading, spacing: 12) {
            Text(heading).font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($focus, equals: .feedback)
            Text("Your bid · " + bid.spoken)
            Text("Recommended · " + exercise.recommended.spoken).font(.headline)
            Divider()
            Text("\(value.highCardPoints) high card points · " + (value.isBalanced ? "Balanced" : "Unbalanced"))
                .font(.headline)
            Text("Shape · " + value.shape.map { String($0) }.joined(separator: "–"))
            Text(exercise.feedback(for: bid))
        }
        .padding().frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

private struct FullAuctionView: View {
    @EnvironmentObject private var learning: LearningStore
    @State private var tracker = HandAttempt()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var size
    @State private var coach = AuctionPractice.deal()
    @State private var table: FreeAuction?
    @State private var resetCount = 0
    @AccessibilityFocusState private var focus: Focus?
    private enum Focus: Hashable { case auction, feedback }

    private var auction: Auction { table?.auction ?? coach.auction }

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Picker("Practice mode", selection: Binding(
                            get: { table != nil },
                            set: { free in
                                if free { table = FreeAuction.deal() }
                                else { table = nil; tracker = HandAttempt(); coach = AuctionPractice.deal() }
                            })) {
                            Text("Guided South").tag(false)
                            Text("All four seats").tag(true)
                        }
                        .pickerStyle(.segmented)
                        Text(table == nil
                             ? "You’re South. Follow the coached auction or explore a different call yourself."
                             : "You choose every call. Each turn shows the next player’s hand. Switching modes deals again.")
                            .font(.subheadline).foregroundStyle(.secondary)
                        Text("\(auction.dealer.name) deals · " + (table?.vulnerability ?? coach.vulnerability).label)
                            .font(.headline).id("auction").accessibilityFocused($focus, equals: .auction)
                        history
                        if let seat = auction.turn {
                            let hand = table?.hand ?? coach.hand
                            HoldingView(title: "\(seat.name) to call", holding: Suit.allCases.map {
                                hand.ranks(in: $0).map(\.symbol).joined()
                            })
                            if table == nil, let attempt = coach.attempt, let step = coach.feedback {
                                feedback(attempt, step)
                                    .id("feedback")
                                    .onAppear {
                                        scroll.scrollTo("feedback", anchor: .top)
                                        focus = .feedback
                                    }
                            } else {
                                calls
                            }
                        } else {
                            result
                        }
                        controls
                    }
                    .padding().frame(maxWidth: 620)
                }
                .background(Color(uiColor: .systemGroupedBackground))
                .onChange(of: resetCount) { _, _ in
                    scroll.scrollTo("auction", anchor: .top)
                    focus = .auction
                }
                .onChange(of: auction.history) { _, _ in
                    scroll.scrollTo("auction", anchor: .top)
                    focus = .auction
                }
                .onChange(of: coach.attempt) { _, call in
                    if call == nil { scroll.scrollTo("auction", anchor: .top); focus = .auction }
                }
            }
            .navigationTitle("Full auctions and play")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }

    private var history: some View {
        let seats = Seat.allCases.sorted {
            ($0.rawValue - auction.dealer.rawValue + 4) % 4 < ($1.rawValue - auction.dealer.rawValue + 4) % 4
        }
        let entries = auction.history
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: size.isAccessibilitySize ? 1 : 4)) {
            if !size.isAccessibilitySize {
                ForEach(seats, id: \.self) { seat in
                    Text(seat.name).font(.caption.bold()).accessibilityHidden(true)
                }
            }
            ForEach(entries.indices, id: \.self) { index in
                let item = entries[index]
                HStack {
                    if size.isAccessibilitySize { Text(item.seat.name) }
                    callLabel(item.call)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(item.seat.name), \(item.call.spoken)")
            }
            if let turn = auction.turn {
                Text(size.isAccessibilitySize ? "\(turn.name) to call" : "?")
                    .bold().accessibilityLabel("\(turn.name) to call")
            }
        }
        .padding(10).background(paper, in: RoundedRectangle(cornerRadius: 12))
    }

    private func callLabel(_ call: AuctionCall) -> some View {
        let red = call.title.contains("♥") || call.title.contains("♦")
        return Text(call.title).font(.headline).foregroundStyle(red ? ruby : Color.primary)
    }

    private var calls: some View {
        let count = size.isAccessibilitySize ? 1 : (size >= .xxLarge ? 3 : 5)
        let legal = auction.legalCalls
        return VStack(alignment: .leading, spacing: 10) {
            Text("Choose your call").font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: count)) {
                ForEach(legal, id: \.self) { call in
                    Button {
                        if table != nil { table?.choose(call) }
                        else {
                            coach.choose(call)
                            if let step = coach.feedback, coach.attempt == call {
                                tracker.noteCall(at: coach.auction.history.count,
                                                 accepted: call == step.call || call == step.alternative)
                            }
                        }
                    } label: {
                        callLabel(call)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(paper, in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain).accessibilityLabel(call.spoken)
                }
            }
        }
    }

    private func feedback(_ attempt: AuctionCall, _ step: AuctionPractice.Step) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(attempt == step.call ? "Well bid" :
                 (attempt == step.alternative ? "Good alternative" : "Compare your call"))
                .font(.title2.bold()).accessibilityFocused($focus, equals: .feedback)
            Text("You chose \(attempt.spoken) · \(HandEvaluation(coach.hand).highCardPoints) points")
            Text("Coach recommends \(step.call.spoken)").font(.headline)
            if attempt == step.alternative {
                Text("Your call earns full credit. Continue with the coach’s bid for this lesson or play your own line below.")
            }
            Text(step.reason)
            Button("Continue with \(step.call.spoken)") {
                coach.proceed()
                if coach.auction.turn == nil { learning.add(tracker.finishAuction()) }
            }
                .buttonStyle(.borderedProminent).tint(felt).foregroundStyle(.white)
            if attempt != step.call {
                Button("Try again") { coach.retry() }.buttonStyle(.bordered)
                Button("Play \(attempt.spoken) and control all seats") { table = coach.explore() }
                    .buttonStyle(.bordered)
            }
        }
        .padding().frame(maxWidth: .infinity, alignment: .leading)
        .background(paper, in: RoundedRectangle(cornerRadius: 12))
    }

    private var result: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Auction complete").font(.title2.bold()).accessibilityAddTraits(.isHeader)
            if let contract = auction.contract {
                let bid = AuctionCall.bid(contract.level, contract.trump)
                let extra = contract.doubling == .undoubled ? "" : (contract.doubling == .doubled ? " doubled" : " redoubled")
                HStack {
                    callLabel(bid)
                    Text("by \(contract.declarer.name)\(extra)")
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(bid.spoken)\(extra) by \(contract.declarer.name)")
                Text("\(contract.target) tricks needed · \(contract.lead.name) leads")
            } else {
                Text("Passed out. All four players passed, so neither side scores.")
            }
            if let round = table == nil ? coach.contractPlay : table?.contractPlay {
                NavigationLink {
                    ContractPlayView(round: round, guidance: table == nil ? coach.review : [])
                } label: {
                    Label(round.defending ? "Defend as South" : "Play the contract", systemImage: "play.fill")
                }.buttonStyle(.borderedProminent).tint(felt).foregroundStyle(.white)
                Text(table == nil ? "Play the same deal. Your guided bidding result is already recorded." :
                     "Open practice uses the same hands you saw while bidding. No practice result is recorded.")
                    .font(.footnote)
            }
            if table == nil {
                DisclosureGroup("Review South’s calls") {
                    ForEach(coach.review.indices, id: \.self) { index in
                        let step = coach.review[index]
                        Text(step.call.spoken).font(.headline).padding(.top, 8)
                        Text(step.reason)
                    }
                }
            }
        }.padding().background(paper, in: RoundedRectangle(cornerRadius: 12))
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Button("Restart auction") {
                resetCount += 1
                if table != nil { table?.restart() } else { coach.restart() }
            }.buttonStyle(.bordered)
            Button("Next deal") {
                resetCount += 1
                if table != nil { table = FreeAuction.deal() } else { tracker = HandAttempt(); coach = AuctionPractice.deal() }
            }.buttonStyle(.borderedProminent).tint(felt).foregroundStyle(.white)
        }.frame(maxWidth: .infinity)
    }
}

private struct ContractPlayView: View {
    @State private var round: ContractPlay
    @State private var reviewing = false
    @State private var planID = UUID()
    @AccessibilityFocusState private var focused: Bool
    let guidance: [AuctionPractice.Step]

    init(round: ContractPlay, guidance: [AuctionPractice.Step]) {
        _round = State(initialValue: round)
        self.guidance = guidance
    }

    private var heading: String {
        let contract = round.contract
        let bid = AuctionCall.bid(contract.level, contract.trump)
        let extra = contract.doubling == .undoubled ? "" : (contract.doubling == .doubled ? " doubled" : " redoubled")
        return "\(bid.spoken)\(extra) by \(contract.declarer.name)"
    }

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(heading).font(.title2.bold()).id("top")
                    Text("\(round.vulnerability.label) · \(round.contract.lead.name) leads first")
                    Text(round.defending ? "Defend as South. Take \(round.target) tricks to defeat the contract." :
                         "Play declarer and dummy. Take \(round.target) tricks to make the contract.")
                    Text("North–South \(round.taken) · East–West \(round.history.count - round.taken)").bold()
                    if let seat = round.turn {
                        Text("Trick \(round.history.count + 1) · Play from \(seat.name)")
                            .font(.headline).accessibilityFocused($focused)
                    } else {
                        Text("\(round.history.last?.winner.name ?? "") won trick \(round.history.count)")
                            .font(.headline).accessibilityFocused($focused)
                    }
                    if !round.current.isEmpty { TrickStrip(plays: round.current) }
                    if let score = round.score {
                        scorePanel(score)
                        Button("Review auction and play") { reviewing = true }.buttonStyle(.borderedProminent)
                        Button("Replay this contract") {
                            planID = UUID()
                            round.replay()
                        }.buttonStyle(.bordered)
                        Text("Go back to the auction to bid again or deal another hand. Play and replay do not add a second practice result.")
                            .font(.footnote)
                    } else if round.paused {
                        Button("Next trick") { round.nextTrick() }.buttonStyle(.borderedProminent)
                    } else {
                        activeHands
                    }
                    DisclosureGroup("Auction") { calls }
                }.padding().frame(maxWidth: 620)
            }.background(Color(uiColor: .systemGroupedBackground))
                .onChange(of: round.current) { _, _ in
                    scroll.scrollTo("top", anchor: .top)
                    focused = true
                }
        }
        .navigationTitle("Play the contract").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $reviewing) { review }
    }

    @ViewBuilder private var activeHands: some View {
        if let plan = round.plan, let lead = round.current.first {
            DisclosureGroup("Plan the play") {
                OpeningPlanView(lead: lead.card.suit, plan: plan).id(planID)
            }
        }
        if round.defending {
            if let cards = round.visible(round.dummy) {
                HoldingView(title: "\(round.dummy.name) · Dummy", holding: Suit.allCases.map { suit in
                    cards.filter { $0.suit == suit }.map { $0.rank.symbol }.joined()
                })
            } else { Text("Choose the opening lead to reveal dummy.") }
        } else { hand(.north) }
        hand(.south)
    }

    @ViewBuilder private func hand(_ seat: Seat) -> some View {
        if let cards = round.visible(seat) {
            let role = seat == round.dummy ? "Dummy" : (round.defending ? "Your hand" : "Declarer")
            Text("\(seat.name) · \(role)").font(.headline)
            CardChoices(cards: cards, legal: round.turn == seat ? round.legal : []) { round.choose($0) }
        }
    }

    private func scorePanel(_ score: DuplicateScore) -> some View {
        let won = round.defending ? 13 - round.taken : round.taken
        let margin = won - round.contract.target
        return VStack(alignment: .leading, spacing: 6) {
            Text(margin < 0 ? "Down \(-margin)" : (margin == 0 ? "Made exactly" : "Made +\(margin)"))
                .font(.title2.bold())
            Text("North–South \(score.northSouth) · East–West \(score.eastWest)").bold()
            DisclosureGroup("Declarer’s duplicate score") {
                if score.penalty > 0 {
                    Text("Undertrick penalty · −\(score.penalty)")
                } else {
                    Text("Contract points · \(score.contractPoints)")
                    Text("Part-score or game bonus · \(score.partScoreOrGameBonus)")
                    if score.slamBonus > 0 { Text("Slam bonus · \(score.slamBonus)") }
                    if score.doublingBonus > 0 { Text("Doubling bonus · \(score.doublingBonus)") }
                    Text("Overtricks · \(score.overtrickPoints)")
                }
            }
        }
    }

    private var calls: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(round.auction.dealer.name) deals · \(round.vulnerability.label)")
            ForEach(round.auction.history.indices, id: \.self) { index in
                let entry = round.auction.history[index]
                HStack {
                    Text(entry.seat.name)
                    Text(entry.call.title).bold()
                        .foregroundStyle(entry.call.title.contains("♥") || entry.call.title.contains("♦") ? ruby : Color.primary)
                }.accessibilityElement(children: .ignore).accessibilityLabel("\(entry.seat.name) · \(entry.call.spoken)")
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private var review: some View {
        NavigationStack {
            List {
                Section("Auction") {
                    Text(heading).font(.headline)
                    calls
                    if !guidance.isEmpty {
                        DisclosureGroup("South’s guided calls") {
                            ForEach(guidance.indices, id: \.self) { index in
                                Text(guidance[index].call.spoken).bold()
                                Text(guidance[index].reason)
                            }
                        }
                    }
                    if let score = round.score { scorePanel(score) }
                }
                if let report = round.analysis {
                    AnalysisSummary(report: report)
                    ForEach(report.rounds) { item in
                        Section("Trick \(item.id) · \(item.trick.winner.name) won") {
                            TrickStrip(plays: item.trick.plays)
                            RoundDetails(report: report, number: item.id)
                        }
                    }
                }
            }
            .navigationTitle("Auction and play").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { reviewing = false } }
        }
    }
}

private struct CourseView: View {
    @Binding var progress: CourseProgress
    @Environment(\.dismiss) private var dismiss
    @State private var confirmRestart = false
    @State private var path: [Int] = []
    @State private var review: [CourseExercise] = []

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    let count = progress.responses.count
                    let missed = progress.missed
                    ProgressView(value: Double(count), total: Double(CourseUnit.exercisesCount)) {
                        Text("\(count) of \(CourseUnit.exercisesCount) answered")
                    }
                    Text("\(count - missed.count) correct · \(missed.count) to review")
                    if !missed.isEmpty {
                        Button {
                            review = missed
                            path.append(0)
                        } label: {
                            Label("Review missed questions", systemImage: "arrow.counterclockwise")
                        }
                    }
                } footer: {
                    Text("Your latest answers are saved on this device. Resetting the course leaves your other practice statistics intact.")
                }
                Section("Lessons") {
                    ForEach(CourseUnit.all) { unit in
                        NavigationLink(value: unit.id) {
                            let count = progress.answered(in: unit)
                            VStack(alignment: .leading, spacing: 5) {
                                Text("\(unit.id). \(unit.title)").font(.headline)
                                Text("\(count) of \(unit.exercises.count) answered")
                                    .foregroundStyle(.secondary).font(.subheadline)
                            }.padding(.vertical, 5)
                        }
                    }
                }
                if !progress.responses.isEmpty {
                    Button("Reset course progress", role: .destructive) { confirmRestart = true }
                }
            }
            .navigationTitle("Acol course")
            .toolbar { Button("Done") { dismiss() } }
            .confirmationDialog("Clear all saved course answers?", isPresented: $confirmRestart) {
                Button("Reset course progress", role: .destructive) { progress = CourseProgress() }
            }
            .navigationDestination(for: Int.self) { id in
                if let unit = CourseUnit.all.first(where: { $0.id == id }) {
                    CourseRound(unit: unit, questions: unit.exercises, progress: $progress)
                } else if id == 0 && !review.isEmpty {
                    CourseRound(unit: nil, questions: review, progress: $progress)
                }
            }
        }
    }
}

private struct CourseRound: View {
    let unit: CourseUnit?
    let questions: [CourseExercise]
    @Binding var progress: CourseProgress
    @State private var index: Int
    @State private var answer: String?
    @State private var showGuide: Bool
    @Environment(\.dismiss) private var dismiss
    @AccessibilityFocusState private var focus: Focus?
    private enum Focus: Hashable { case question, feedback }

    init(unit: CourseUnit?, questions: [CourseExercise], progress: Binding<CourseProgress>) {
        self.unit = unit
        self.questions = questions
        _progress = progress
        _showGuide = State(initialValue: unit != nil)
        let done = progress.wrappedValue.responses
        _index = State(initialValue: questions.firstIndex { done[$0.id] == nil } ?? 0)
    }

    private var item: CourseExercise { questions[index] }

    private var topic: CourseUnit? {
        unit ?? CourseUnit.all.first { lesson in lesson.exercises.contains { $0.id == item.id } }
    }

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(topic?.title ?? "Review").font(.title.bold())
                        .accessibilityAddTraits(.isHeader).id("top")
                    if let topic {
                        DisclosureGroup("What to look for", isExpanded: $showGuide) {
                            Text(topic.guide).padding(.vertical, 8)
                        }
                    }
                    Menu {
                        ForEach(questions.indices, id: \.self) { position in
                            let question = questions[position]
                            let status = progress.responses[question.id] == nil ? "Unanswered" :
                                (progress.needsReview(question) ? "Review" : "Correct")
                            Button("Question \(position + 1) · \(status)") {
                                move(to: position, scroll: scroll)
                            }
                        }
                    } label: {
                        Label("Question \(index + 1) of \(questions.count)", systemImage: "list.number")
                            .frame(minHeight: 44)
                    }
                    Text(item.question).font(.headline).accessibilityFocused($focus, equals: .question)
                    if !item.holding.isEmpty {
                        HoldingView(title: topic?.id == 11 ? "West · Your hand" : "South · Your hand",
                                    holding: item.holding)
                    }
                    ForEach(item.choices, id: \.self) { choice in
                        choiceButton(choice)
                    }
                    if let answer {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(answer == item.alternative ? "Good alternative" :
                                 (item.accepts(answer) ? "Well done" : "Review your answer"))
                                .font(.title2.bold()).accessibilityFocused($focus, equals: .feedback)
                            Text("You chose \(spoken(answer))")
                            if answer != item.answer {
                                Text("Recommended · \(spoken(item.answer))").font(.headline)
                            }
                            Text(item.explanation)
                            if index + 1 < questions.count {
                                Button("Next question") { move(to: index + 1, scroll: scroll) }
                                    .buttonStyle(.borderedProminent).tint(felt).foregroundStyle(.white)
                            } else {
                                Button("Back to course") { dismiss() }
                                    .buttonStyle(.borderedProminent).tint(felt).foregroundStyle(.white)
                            }
                            Button("Try again") { move(to: index, scroll: scroll) }
                                .buttonStyle(.bordered)
                        }
                        .padding().frame(maxWidth: .infinity, alignment: .leading)
                        .background(paper, in: RoundedRectangle(cornerRadius: 12))
                        .id("feedback")
                        .onAppear {
                            scroll.scrollTo("feedback", anchor: .top)
                            focus = .feedback
                        }
                    }
                }
                .padding().frame(maxWidth: 620)
            }
            .background(Color(uiColor: .systemGroupedBackground))
        }
        .navigationTitle(unit == nil ? "Review" : "Lesson \(unit?.id ?? 0)")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func move(to position: Int, scroll: ScrollViewProxy) {
        index = position
        showGuide = false
        answer = nil
        scroll.scrollTo("top", anchor: .top)
        focus = .question
    }

    private func choiceButton(_ choice: String) -> some View {
        let red = choice.contains("♥") || choice.contains("♦")
        return Button {
            guard answer == nil else { return }
            answer = choice
            progress.record(choice, for: item)
        } label: {
            Text(choice).font(.headline)
                .foregroundStyle(red ? ruby : Color.primary)
                .padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 48)
                .background(paper, in: RoundedRectangle(cornerRadius: 10))
                .overlay {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(answer == choice ? Color.primary : Color.gray,
                                      lineWidth: answer == choice ? 3 : 1)
                }
        }
        .buttonStyle(.plain).disabled(answer != nil)
        .accessibilityLabel(spoken(choice))
        .accessibilityAddTraits(answer == choice ? .isSelected : [])
    }

    private func spoken(_ value: String) -> String {
        if value.hasSuffix("NT") { return String(value.dropLast(2)) + " no trump" }
        guard let suit = Suit.allCases.first(where: { value.hasSuffix($0.symbol) }) else { return value }
        let prefix = String(value.dropLast())
        if topic?.id == 11 || topic?.id == 12 {
            return rankName(prefix) + " of " + suit.name.lowercased()
        }
        return prefix + " " + suit.name.lowercased()
    }
}

private extension Card {
    var face: String { (rank == .ten ? "10" : rank.symbol) + suit.symbol }
    var spoken: String { rankName(rank.symbol) + " of " + suit.name.lowercased() }
}

private struct CardChoices: View {
    let cards: [Card]
    let legal: [Card]
    let choose: (Card) -> Void
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: size.isAccessibilitySize ? 100 : 54))], spacing: 8) {
            ForEach(cards, id: \.self) { card in
                Button { choose(card) } label: {
                    Text(card.face).font(.title3.bold()).foregroundStyle(card.suit.ink)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(paper, in: RoundedRectangle(cornerRadius: 8))
                        .overlay {
                            RoundedRectangle(cornerRadius: 8).strokeBorder(Color.secondary)
                        }
                }
                .buttonStyle(.plain).accessibilityLabel(card.spoken)
                .disabled(!legal.contains(card)).opacity(legal.contains(card) ? 1 : 0.45)
            }
        }
    }
}

private struct LeadTrainer: View {
    private let focusHand: FocusHand?

    init(focusHand: FocusHand? = nil) {
        self.focusHand = focusHand
    }

    @EnvironmentObject private var learning: LearningStore
    @State private var tracker = HandAttempt()
    @Environment(\.dismiss) private var dismiss
    @State private var round = LeadPractice.deal()
    @AccessibilityFocusState private var feedback: Bool

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if let focusHand { Text(focusHand.label).font(.headline) }
                        Text("South plays \(round.game.spoken)").font(.title.bold()).id("top")
                        HoldingView(title: "West · Your hand", holding: Suit.allCases.map {
                            round.hand.ranks(in: $0).map(\.symbol).joined()
                        })
                        let suit = round.advice.card.suit
                        Text("You’ve chosen to lead \(suit.name.lowercased()). Which card?").font(.headline)
                        DisclosureGroup("Our lead agreements") {
                            Text("Against no trumps lead the top of a sequence, including a broken sequence like K-Q-10-4. With an interior sequence like K-J-10-4 or A-10-9-8, lead the jack or ten respectively. Otherwise lead fourth highest from length headed by an honour. Against suits use ace from ace–king, king from king–queen and high from two small cards.")
                            AcolReferenceButton()
                        }
                        let candidates = round.hand.cards.filter { $0.suit == suit }
                        CardChoices(cards: candidates, legal: round.answer == nil ? candidates : []) { card in
                            round.choose(card)
                            if round.answer == card, let result = tracker.finish(.lead, success: card == round.advice.card) {
                                if let focusHand { focusHand.record(result) } else { learning.add(result) }
                            }
                        }
                        if let answer = round.answer {
                            let best = round.advice.card
                            VStack(alignment: .leading, spacing: 10) {
                                Text(answer == best ? "Well led" : "Review your lead").font(.title2.bold())
                                    .accessibilityFocused($feedback)
                                Text("Your lead · \(answer.spoken)")
                                Text("Recommended · \(best.spoken)").bold()
                                Text(round.advice.reason)
                                Button("Try again") { round.retry(); scroll.scrollTo("top", anchor: .top) }
                                    .buttonStyle(.bordered)
                            }
                            .id("review").onAppear {
                                scroll.scrollTo("review", anchor: .top)
                                feedback = true
                            }
                        }
                        if let focusHand {
                            if round.answer != nil {
                                Button(focusHand.next, action: focusHand.advance)
                                    .buttonStyle(.borderedProminent).tint(felt).foregroundStyle(.white)
                            }
                        } else {
                            Button("Next hand") { tracker = HandAttempt(); round = LeadPractice.deal(); scroll.scrollTo("top", anchor: .top) }
                                .buttonStyle(.borderedProminent).tint(felt).foregroundStyle(.white)
                        }
                    }.padding().frame(maxWidth: 620)
                }.background(Color(uiColor: .systemGroupedBackground))
            }
            .navigationTitle("Opening leads").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}

private struct TrickStrip: View {
    let plays: [Play]
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: size.isAccessibilitySize ? 2 : 4)) {
            ForEach(plays, id: \.seat) { play in
                VStack(spacing: 5) {
                    Text(play.seat.name).font(.caption.bold())
                    Text(play.card.face).font(.title2.bold()).foregroundStyle(play.card.suit.ink)
                }
                .frame(maxWidth: .infinity, minHeight: 66)
                .background(paper, in: RoundedRectangle(cornerRadius: 8))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(play.seat.name) played \(play.card.spoken)")
            }
        }
    }
}

private struct DefenceTrainer: View {
    @EnvironmentObject private var learning: LearningStore
    @State private var table = DefenceTable.deal(.noTrump, as: .west)
    @State private var tracker = HandAttempt()
    @State private var replacement: DefenceTable.Position?
    @State private var game = PracticeGame.noTrump
    @State private var confirm = false
    @State private var reveal = false
    @State private var reviewing = false
    @AccessibilityFocusState private var focused: Bool

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Defend \(table.game.spoken) as \(table.position.rawValue)").font(.title2.bold()).id("top")
                    Text("South declares · \(table.vulnerability.label)")
                    Text("East–West \(table.taken) · North–South \(table.history.count - table.taken)").bold()
                    Text("Take \(table.target) tricks to defeat the contract.")
                    Text(instruction).font(.headline).accessibilityFocused($focused)
                    if !table.current.isEmpty { TrickStrip(plays: table.current) }
                    if table.paused || table.score != nil {
                        completed
                    } else {
                        decision
                    }
                    controls
                }.padding().frame(maxWidth: 620)
            }.background(Color(uiColor: .systemGroupedBackground))
            .onChange(of: table.current) { _, _ in
                scroll.scrollTo("top", anchor: .top)
                focused = true
            }
        }
        .navigationTitle("Defence trainer").navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Leave this unfinished defence?", isPresented: $confirm) {
            Button("Start again", role: .destructive) { start() }
        }
        .sheet(isPresented: $reviewing) { DefenceHistory(table: table) }
    }

    private var instruction: String {
        if table.paused || table.score != nil {
            return "\(table.history.last?.winner.name ?? "") won trick \(table.history.count)"
        }
        let position = ["Lead", "Play second", "Play third", "Play fourth"][table.current.count]
        return "Trick \(table.history.count + 1) · \(position) as \(table.position.rawValue)"
    }

    @ViewBuilder private var decision: some View {
        if let dummy = table.dummy {
            HoldingView(title: "North · Dummy", holding: Suit.allCases.map { suit in
                dummy.filter { $0.suit == suit }.map { $0.rank.symbol }.joined()
            })
        } else {
            Text("Choose your opening lead to reveal dummy.")
        }
        Text("\(table.position.rawValue) · Your hand").font(.headline)
        CardChoices(cards: table.hand, legal: table.legal) { card in
            reveal = false
            table.choose(card)
            if table.score != nil {
                learning.add(tracker.finish(.defence, success: table.taken >= table.target, contract: table.game.rawValue))
            }
        }
        Button(reveal ? "Hide hint" : "Show hint") { reveal.toggle() }
        if reveal, let hint = table.hint { DefenceAdvice(hint: hint) }
    }

    @ViewBuilder private var completed: some View {
        if let score = table.score {
            Text(table.taken >= table.target ? "Contract defeated" : "South made the contract").font(.title2.bold())
            Text("East–West score · \(score.eastWest)").bold()
        } else {
            Button("Next trick") { table.nextTrick() }
                .buttonStyle(.borderedProminent).tint(felt).foregroundStyle(.white)
        }
        if let comment = table.fourthSeatReview(at: table.history.count - 1) { Text(comment) }
        if let note = table.notes.last { DefenceAdvice(hint: note) }
    }

    @ViewBuilder private var controls: some View {
        if !table.history.isEmpty {
            Button("Review completed tricks (\(table.history.count))") { reviewing = true }.buttonStyle(.bordered)
        }
        DisclosureGroup("How to defend") {
            Text("West leads. Defend one seat while your partner and both declaring hands play automatically. Follow suit when you can. The coach uses your cards, exposed dummy and public play. Its suggestions are examples and other plays can work. Only the first finished result counts, even when you use hints.")
        }
        Button("Replay this deal") { prepare(nil, table.game) }.buttonStyle(.bordered)
        Menu("New defence deal") {
            ForEach(DefenceTable.Position.allCases, id: \.self) { seat in
                Section(seat.rawValue) {
                    ForEach(PracticeGame.allCases, id: \.self) { contract in
                        Button("\(seat.rawValue) · \(contract.spoken)") { prepare(seat, contract) }
                    }
                }
            }
        }.buttonStyle(.borderedProminent).tint(felt).foregroundStyle(.white)
    }

    private func prepare(_ seat: DefenceTable.Position?, _ contract: PracticeGame) {
        replacement = seat
        game = contract
        if table.score == nil && !table.notes.isEmpty { confirm = true }
        else { start() }
    }

    private func start() {
        reveal = false
        if let replacement {
            tracker = HandAttempt()
            table = DefenceTable.deal(game, as: replacement)
        } else { table.restart() }
    }
}

private struct DefenceAdvice: View {
    let hint: DefenceTable.Advice
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Coach’s suggestion · \(hint.card.spoken)").bold()
            Text(hint.reason)
        }.padding().frame(maxWidth: .infinity, alignment: .leading)
            .background(paper, in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct AnalysisSummary: View {
    let report: HandAnalysis

    var body: some View {
        Section("How the hand unfolded") {
            Text(report.made ? "\(report.game.declarer.name) made the contract" : "The defenders defeated the contract").font(.headline)
            Text("Your side took \(report.taken) tricks against a target of \(report.target).")
            Text("Trick \(report.settledAt) secured the result. Later tricks can still affect the score.")
            if let plan = report.openingCount {
                if report.game.trump == nil {
                    Text("The opening plan counted \(plan) top winners on paper. You finished with \(report.taken) tricks. Check how entries and suit development affected the total.")
                } else {
                    Text("The opening plan estimated \(plan) potential losers. You lost \(13 - report.taken) tricks. Look for ruffs and discards that changed the count.")
                }
            }
            if let trump = report.game.trump {
                let leader = report.game.lead
                let partner = leader.next.next
                let first = report.cards(leader, before: 1).filter { $0.suit == trump }.count
                let second = report.cards(partner, before: 1).filter { $0.suit == trump }.count
                let ruffs = report.rounds.filter { $0.ruffed }.count
                Text("Starting trumps · \(leader.name) \(first), \(partner.name) \(second). Tricks won by ruffing across both sides · \(ruffs).")
            }
            DisclosureGroup("Winners by suit") {
                ForEach(Suit.allCases, id: \.self) { suit in
                    let wins = report.rounds.filter { round in
                        round.trick.plays.contains { $0.seat == round.trick.winner && $0.card.suit == suit }
                    }
                    let ns = wins.filter { $0.trick.winner == .north || $0.trick.winner == .south }.count
                    VStack(alignment: .leading) {
                        Text("\(suit.symbol) \(suit.name)").bold().foregroundStyle(suit.ink)
                        Text("North–South \(ns) · East–West \(wins.count - ns)")
                    }.accessibilityElement(children: .combine)
                }
                Text("Counted by the winning card’s suit. Ruffs count as trump wins.").font(.footnote)
            }
            DisclosureGroup("All four starting hands") {
                ReviewHoldings(report: report, number: 1)
            }
        }
        Section("Decisions to revisit") {
            ForEach(report.priorities) { moment in
                VStack(alignment: .leading, spacing: 5) {
                    Text("Trick \(moment.id) · \(moment.reconsider ? "Compare plays" : "What worked")").bold()
                    Text(comment(moment))
                }
            }
            if report.priorities.isEmpty {
                Text("No clear examples stood out. Review the opening lead and the trick that secured the result.")
            }
            Text("On replay").bold()
            Text(replay)
            Text("An alternative can win the current trick without improving the final result. Ducking or unblocking may be deliberate.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    private func comment(_ moment: HandAnalysis.Moment) -> String {
        let play = "\(moment.play.seat.name)’s \(moment.play.card.spoken)"
        let other = moment.alternative?.spoken ?? "alternative card"
        switch moment.finding {
        case .declinedWinner: return "\(play) let the opponents win. The \(other) would have won in fourth seat."
        case .cheaperWinner: return "\(play) won. The \(other) would also have won and kept the higher card available."
        case .keptHighCard: return "\(play) took the trick as cheaply as possible, keeping the \(other) for later."
        case .letPartnerWin: return "\(play) left the lead with the other hand on your side. You kept the \(other) instead of overtaking."
        case .ruff: return "\(play) won by ruffing a side suit."
        case .overruff: return "\(play) beat an opponent’s lower trump to win the trick."
        case .promoted: return "\(play) won after every higher card in that suit had gone."
        }
    }

    private var replay: String {
        if let first = report.priorities.first(where: { $0.reconsider }), let other = first.alternative {
            return "Repeat the same plays up to trick \(first.id). Try the \(other) from \(first.play.seat.name) and compare who leads next and which entries remain."
        }
        if report.game.trump != nil {
            return "Count trumps after each round. Check whether drawing another round would remove a useful ruff."
        }
        return report.defender == nil
            ? "Count your top winners before trick one. Keep an entry to the suit you plan to establish."
            : "Follow the opening suit. Check when partner can regain the lead to cash established winners."
    }
}

private struct ReviewHoldings: View {
    let report: HandAnalysis
    let number: Int

    var body: some View {
        ForEach(Seat.allCases, id: \.self) { seat in
            let cards = report.cards(seat, before: number)
            HoldingView(title: seat.name, holding: Suit.allCases.map { suit in
                cards.filter { $0.suit == suit }.map { $0.rank.symbol }.joined()
            })
        }
    }
}

private struct RoundDetails: View {
    let report: HandAnalysis
    let number: Int

    var body: some View {
        let round = report.rounds[number - 1]
        Text("After trick \(number) · North–South \(round.northSouth) · East–West \(round.eastWest)").font(.subheadline)
        if let left = round.trumpsLeft {
            Text("Trumps left across all hands · \(left)").font(.subheadline)
        }
        if number == report.settledAt { Text("Contract result secured here").bold() }
        DisclosureGroup("Hands before trick \(number)") {
            ReviewHoldings(report: report, number: number)
        }
    }
}

private struct DefenceHistory: View {
    let table: DefenceTable
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let report = table.analysis
        return NavigationStack {
            List {
                if let report {
                    AnalysisSummary(report: report)
                    if let score = table.score {
                        Text("\(table.game.spoken) · East–West score \(score.eastWest)")
                    }
                }
                ForEach(table.history.indices, id: \.self) { index in
                    let trick = table.history[index]
                    Section("Trick \(index + 1) · \(trick.winner.name) won") {
                        TrickStrip(plays: trick.plays)
                        if let play = trick.plays.first(where: { $0.seat == table.position.seat }) {
                            Text("You played \(play.card.spoken)")
                        }
                        if let comment = table.fourthSeatReview(at: index) { Text(comment) }
                        DefenceAdvice(hint: table.notes[index])
                        if let report { RoundDetails(report: report, number: index + 1) }
                    }
                }
            }
            .navigationTitle("Defence review").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}

private struct TechniquePractice: View {
    @State private var topic = PlayTechnique.finesse
    @State private var index = 0
    @State private var selected: String?

    var body: some View {
        let drills = topic.drills
        let drill = drills[index]
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Menu {
                    ForEach(PlayTechnique.allCases, id: \.self) { technique in
                        Button(technique.rawValue) {
                            selected = nil
                            index = 0
                            topic = technique
                        }
                    }
                } label: {
                    Label(topic.rawValue, systemImage: "chevron.down.circle").font(.headline)
                }
                Text(topic.guide)
                Text("No trumps · Question \(index + 1) of \(drills.count)").font(.subheadline)
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(drill.suit.symbol) \(drill.suit.name)").foregroundStyle(drill.suit.ink)
                    Text("North   \(drill.north)")
                    Text("South   \(drill.south)")
                }.font(.title3.bold()).frame(maxWidth: .infinity, alignment: .leading)
                    .padding().background(paper, in: RoundedRectangle(cornerRadius: 12))
                Text(drill.question).font(.headline)
                if let selected {
                    Text(selected == drill.answer ? "Correct · \(selected)" : "You chose \(selected). Answer · \(drill.answer)")
                        .bold().accessibilityAddTraits(.isHeader)
                    Text(drill.explanation)
                    Button(index + 1 < drills.count ? "Next question" : "Next technique") {
                        self.selected = nil
                        if index + 1 < drills.count { index += 1 }
                        else {
                            index = 0
                            switch topic {
                            case .finesse: topic = .entry
                            case .entry: topic = .establish
                            case .establish: topic = .finesse
                            }
                        }
                    }.buttonStyle(.borderedProminent)
                    Button("Try again") { self.selected = nil }
                } else {
                    ForEach(drill.choices, id: \.self) { choice in
                        Button { selected = choice } label: {
                            Text(choice).frame(maxWidth: .infinity, minHeight: 44)
                        }.buttonStyle(.bordered)
                    }
                }
                Text("These single-suit exercises are unscored. Use the topic menu to switch techniques.")
                    .font(.footnote).foregroundStyle(.secondary)
            }.padding().frame(maxWidth: 620)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("Declarer techniques").navigationBarTitleDisplayMode(.inline)
    }
}

private struct TechniqueHints: View {
    let cues: [TechniqueCue]
    let suitContract: Bool

    var body: some View {
        if !cues.isEmpty {
            DisclosureGroup("Ideas for this deal") {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Recheck these ideas after the opening trick. The defenders’ hands are hidden.")
                    if suitContract { Text("Before playing a side suit, consider whether a defender could ruff.") }
                    ForEach(cues, id: \.technique) { cue in
                        Text("\(cue.suit.symbol) \(cue.suit.name) · \(cue.technique.rawValue)")
                            .font(.headline).foregroundStyle(cue.suit.ink)
                        Text(cue.message)
                    }
                }.padding(.vertical, 8)
            }
        }
    }
}

private struct OpeningPlanView: View {
    let lead: Suit
    let plan: DeclarerPlan
    @State private var estimate = 0
    @State private var revealed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let seat = plan.reference {
                Text("Count possible losers from \(seat.name), the longer trump hand (South on a tie). You can lose \(13 - plan.target) tricks.")
                let outside = plan.outsideTrumps
                Text("For each side suit, check as many top ranks as \(seat.name) has cards. Count one risk for each missing rank across both hands. For trumps, assume a \((outside + 1) / 2)–\(outside / 2) split and check only the rounds needed to draw them.")
            } else {
                Text("Count top winners for \(plan.target) tricks. Start at each ace and stop at the first missing rank. Both hands follow together, so A K opposite Q J gives only two rounds.")
            }
            ForEach(plan.rows, id: \.suit) { row in
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(row.suit.symbol) \(row.suit.name)\(row.suit == plan.trump ? " · Trumps" : "")")
                        .font(.headline).foregroundStyle(row.suit.ink)
                    Text("North  \(cards(row.north))")
                    Text("South  \(cards(row.south))")
                    if revealed {
                        if plan.trump == nil {
                            Text("Top winners · \(row.winners)").bold()
                        } else {
                            Text("Possible losers · \(row.gaps.count)").bold()
                            if row.rounds == 0 { Text("No rounds to cover.") }
                            else if row.gaps.isEmpty { Text("Top ranks covered · \(row.rounds)") }
                            else { Text("Missing from the top \(row.rounds) · \(cards(row.gaps))") }
                        }
                    }
                }.accessibilityElement(children: .combine)
            }
            if revealed {
                Text("Your count · \(estimate)   BridgeFluent · \(plan.count)").font(.headline)
                Text(advice)
                TechniqueHints(cues: plan.cues(excluding: lead), suitContract: plan.trump != nil)
                Button("Try counting again") { revealed = false }
            } else {
                Stepper(value: $estimate, in: 0...13) {
                    Text(plan.trump == nil ? "My winners · \(estimate)" : "My possible losers · \(estimate)")
                }
                Button("Compare counts") { revealed = true }.buttonStyle(.bordered)
            }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
    }

    private func cards(_ ranks: [Rank]) -> String {
        ranks.isEmpty ? "Void" : ranks.map { $0 == .ten ? "10" : $0.symbol }.joined(separator: " ")
    }

    private var advice: String {
        let gap = plan.toDevelop
        if plan.trump == nil {
            if plan.suitTotal > 13 { return "The suits add up to \(plan.suitTotal), but there are only 13 tricks. Choose which winners to keep when discarding." }
            if gap == 0 { return "You have enough top tricks on paper. Check for blockages and keep an entry to each hand before cashing them." }
            let candidates = plan.rows.filter { $0.winners < max($0.north.count, $0.south.count) }
            let longest = candidates.max { max($0.north.count, $0.south.count) < max($1.north.count, $1.south.count) }
            let suit = longest?.suit.name.lowercased() ?? "your long suit"
            return "Extra tricks needed · \(gap). Could you establish \(suit) before the defenders run their suit? Keep an entry to reach any new winners."
        }
        let goal = gap == 0 ? "Within your allowance on paper." : "Losers to eliminate · \(gap)."
        let warning = "This is an estimate. A bad break, a finesse or the opening lead can change it."
        if let row = plan.rows.first(where: { $0.ruffCandidate }) {
            return "\(goal) Could you ruff \(row.suit.name.lowercased()) in the other hand? Check entries and save enough trumps before drawing the rest. \(warning)"
        }
        return "\(goal) Look for a discard on a side-suit winner and check whether it is safe to draw trumps first. \(warning)"
    }
}

private struct DeclarerTrainer: View {
    @State private var planID = UUID()
    @EnvironmentObject private var learning: LearningStore
    @State private var tracker = HandAttempt()
    @Environment(\.dismiss) private var dismiss
    @State private var table = DeclarerTable.deal(.noTrump)
    @State private var reviewing = false
    @State private var replacement: PracticeGame?
    @State private var confirm = false
    @AccessibilityFocusState private var status: Bool

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("South · \(table.game.spoken)").font(.title2.bold()).id("top")
                        Text(table.vulnerability.label).font(.subheadline)
                        Text("You \(table.taken) · Defenders \(table.lost) · Target \(table.target)").bold()
                        Text(instruction).font(.headline).accessibilityFocused($status)
                        if !table.current.isEmpty { TrickStrip(plays: table.current) }
                        if let score = table.score {
                            summary(score)
                        } else {
                            DisclosureGroup("Plan the play") {
                                if let plan = table.openingPlan, let lead = table.current.first {
                                    OpeningPlanView(lead: lead.card.suit, plan: plan).id(planID)
                                } else {
                                    Text(table.planningHint).frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                            if table.paused {
                                Button("Next trick") { table.nextTrick() }
                                    .buttonStyle(.borderedProminent).tint(felt).foregroundStyle(.white)
                            }
                            hand("North · Dummy", cards: table.dummy, seat: .north)
                            hand("South · Your hand", cards: table.south, seat: .south)
                        }
                        DisclosureGroup("How to play") {
                            Text("West leads. Play both North and South, following suit when possible. Only playable cards are active. After the lead, defenders can see dummy and the cards played. Your South hand stays hidden from them. The deal has game values but the contract can fail. Choosing a new game deals a fresh board.")
                        }
                        Button("Replay this deal") { replace(with: nil) }.buttonStyle(.bordered)
                        Menu("New deal") {
                            ForEach(PracticeGame.allCases, id: \.self) { game in
                                Button(game.spoken) { replace(with: game) }
                            }
                        }.buttonStyle(.borderedProminent).tint(felt).foregroundStyle(.white)
                    }.padding().frame(maxWidth: 620)
                }
                .background(Color(uiColor: .systemGroupedBackground))
                .onChange(of: table.current) { _, _ in
                    scroll.scrollTo("top", anchor: .top)
                    status = true
                }
            }
            .navigationTitle("Declarer play").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
            .sheet(isPresented: $reviewing) {
                HandReview(table: table)
            }
            .confirmationDialog("Leave this unfinished hand?", isPresented: $confirm) {
                Button("Start again", role: .destructive) { start() }
            }
        }
    }

    private func replace(with game: PracticeGame?) {
        replacement = game
        if table.score == nil && (table.history.count > 0 || table.current.count > 1) { confirm = true }
        else { start() }
    }

    private func start() {
        planID = UUID()
        if let replacement {
            tracker = HandAttempt()
            table = DeclarerTable.deal(replacement)
        }
        else { table.restart() }
    }

    private var instruction: String {
        if let turn = table.turn {
            return "Trick \(table.history.count + 1) · Play from \(turn == .north ? "dummy" : "South")"
        }
        return "\(table.history.last?.winner.name ?? "") won trick \(table.history.count)"
    }

    private func hand(_ title: String, cards: [Card], seat: Seat) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            CardChoices(cards: cards, legal: table.turn == seat ? table.legal : []) { card in
                table.choose(card)
                if table.score != nil {
                    learning.add(tracker.finish(.declarer, success: table.taken >= table.target, contract: table.game.rawValue))
                }
            }
        }
    }

    private func summary(_ score: DuplicateScore) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(table.taken >= table.target ? "Contract made" : "Down \(table.target - table.taken)")
                .font(.title.bold())
            Text("North–South score · \(score.northSouth)").font(.headline)
            Button("Review all 13 tricks") { reviewing = true }
                .buttonStyle(.borderedProminent).tint(felt).foregroundStyle(.white)
        }
    }
}

private struct HandReview: View {
    let table: DeclarerTable
    @Environment(\.dismiss) private var dismiss
    @State private var highlightsOnly = false

    var body: some View {
        let report = table.analysis
        let tricks = table.review
        let featured = Set(report?.priorities.map(\.id) ?? [])
        let highlights = tricks.filter { featured.contains($0.id) || ($0.finding != .won && $0.finding != .lost) }
        return NavigationStack {
            List {
                Section {
                    Text("\(table.game.spoken) · Target \(table.target) tricks")
                        .font(.headline)
                    Text("You won \(table.taken) tricks. The defenders won \(table.lost).")
                    if let score = table.score {
                        DisclosureGroup("North–South score · \(score.northSouth)") {
                            Text(table.vulnerability.label)
                            if score.penalty > 0 {
                                Text("Undertricks · \(table.target - table.taken)")
                                Text("Penalty · −\(score.penalty)")
                            } else {
                                Text("Contract · \(score.contractPoints)")
                                Text("Game bonus · \(score.partScoreOrGameBonus)")
                                Text("Overtricks · \(score.overtrickPoints)")
                            }
                        }
                    }
                    Text("Look for ruffs, overruffs and chances to change hands when playing last. Winning a trick now may change what happens later. These notes do not predict the best result for the whole board.")
                        .font(.subheadline)
                    if !highlights.isEmpty {
                        Toggle("Highlights only (\(highlights.count))", isOn: $highlightsOnly)
                    }
                }
                if let report { AnalysisSummary(report: report) }
                ForEach(highlightsOnly ? highlights : tricks) { item in
                    Section {
                        TrickStrip(plays: item.trick.plays)
                        Text(item.explanation)
                        if let report { RoundDetails(report: report, number: item.id) }
                    } header: {
                        Text("Trick \(item.id) · \(item.trick.winner.name) won")
                    }
                }
            }
            .navigationTitle("Hand review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
