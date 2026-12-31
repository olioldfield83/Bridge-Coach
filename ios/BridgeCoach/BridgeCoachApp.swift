import SwiftUI
import BridgeCore

@main
struct BridgeCoachApp: App {
    @AppStorage("appearance") private var appearance = "System"

    var body: some Scene {
        WindowGroup {
            HomeView()
                .preferredColorScheme(appearance == "Light" ? .light : appearance == "Dark" ? .dark : nil)
        }
    }
}

private struct HomeView: View {
    @State private var selection: Lesson.Topic?
    @State private var settings = false
    @State private var showingDeal = false
    @AppStorage("appearance") private var appearance = "System"

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("BRITISH ACOL").font(.caption.bold()).tracking(2)
                        Text("Three decisions at the bridge table")
                            .font(.system(.title, design: .serif, weight: .bold))
                        Text("Try a short exercise in each topic.").font(.subheadline)
                    }
                    .foregroundStyle(.white)
                    .padding(.vertical, 12)
                    .listRowBackground(felt)
                }
                Section("Explore") {
                    Button("Deal a hand", systemImage: "suit.club.fill") {
                        showingDeal = true
                    }
                }
                Section("Practise") {
                    ForEach(Lesson.samples) { lesson in
                        NavigationLink(value: lesson.topic) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(lesson.topic.rawValue).font(.headline)
                                Text(lesson.title).font(.subheadline).foregroundStyle(.secondary)
                            }.padding(.vertical, 6)
                        }
                    }
                }
            }
            .navigationTitle("Bridge Coach")
            .toolbar {
                Button("Settings", systemImage: "gearshape") { settings = true }
            }
        } detail: {
            if let lesson = Lesson.samples.first(where: { $0.topic == selection }) {
                ExerciseView(lesson: lesson).id(lesson.id)
            } else {
                ContentUnavailableView("Choose an exercise", systemImage: "suit.spade.fill",
                                       description: Text("Select a topic in the sidebar to begin."))
            }
        }
        .sheet(isPresented: $showingDeal) {
            DealView()
        }
        .sheet(isPresented: $settings) {
            NavigationStack {
                Form {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(["System", "Light", "Dark"], id: \.self) { Text($0) }
                    }
                    Section("Privacy") {
                        Text("Deals and practice answers stay in memory during practice. Bridge Coach saves only your appearance preference on this device. Choose System to return to the default.")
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
}

private let felt = Color(red: 0.025, green: 0.26, blue: 0.21)

private struct ExerciseView: View {
    @State private var attempt: Attempt
    @AccessibilityFocusState private var readingFeedback: Bool

    init(lesson: Lesson) {
        _attempt = State(initialValue: Attempt(lesson))
    }

    private var lesson: Lesson { attempt.lesson }

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(lesson.title).font(.system(.title, design: .serif, weight: .bold))
                    Text(lesson.situation)
                    HoldingView(
                        title: lesson.topic == .lead ? "West · Your hand" : "South · Starting hand",
                        holding: lesson.holding
                    )
                    Text(lesson.question).font(.headline)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 88))]) {
                        ForEach(lesson.choices.indices, id: \.self) { index in
                            let choice = lesson.choices[index]
                            Button {
                                attempt.select(index)
                            } label: {
                                Text(choice.text)
                                    .font(.title3.bold())
                                    .frame(maxWidth: .infinity, minHeight: 48)
                                    .foregroundStyle(choice.text.contains("♥") ? Color.red : Color.primary)
                                    .background(.background, in: RoundedRectangle(cornerRadius: 10))
                                    .overlay(RoundedRectangle(cornerRadius: 10)
                                        .stroke(attempt.answer?.text == choice.text ? Color.accentColor : .secondary,
                                                lineWidth: attempt.answer?.text == choice.text ? 3 : 1))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(spoken(choice.text))
                            .disabled(attempt.answer != nil)
                        }
                    }
                    if let answer = attempt.answer,
                       let best = lesson.choices.first(where: { $0.recommended }) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(answer.recommended ? "Well played" : "Review your choice")
                                .font(.title2.bold()).accessibilityFocused($readingFeedback)
                            Text("You chose " + spoken(answer.text) + ".")
                            Text(answer.explanation)
                            if !answer.recommended {
                                Text("Recommended · " + spoken(best.text)).font(.headline)
                                Text(best.explanation)
                            }
                            Button("Try again") {
                                attempt = Attempt(lesson)
                                scroll.scrollTo("start", anchor: .top)
                            }.buttonStyle(.borderedProminent)
                        }
                        .padding().frame(maxWidth: .infinity, alignment: .leading)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
                        .id("feedback")
                        .onAppear {
                            scroll.scrollTo("feedback", anchor: .top)
                            readingFeedback = true
                        }
                    }
                }
                .padding().frame(maxWidth: 620).id("start")
            }
        }
        .navigationTitle(lesson.topic.rawValue)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func spoken(_ choice: String) -> String {
        switch choice {
        case "1♠": return "one spade"
        case "1NT": return "one no trump"
        case "Pass": return "pass"
        default:
            return rankName(String(choice.prefix(1))) + (choice.hasSuffix("♥") ? " of hearts" : " of spades")
        }
    }
}

private func rankName(_ rank: String) -> String {
    ["A": "ace", "K": "king", "Q": "queen", "J": "jack", "T": "ten"][rank] ?? rank
}

private struct HoldingView: View {
    let title: String
    let holding: [String]
    private let symbols = ["♠", "♥", "♦", "♣"]
    private let suits = ["Spades", "Hearts", "Diamonds", "Clubs"]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.bold()).foregroundStyle(.white)
            ForEach(holding.indices, id: \.self) { i in
                let ranks = holding[i].map { String($0) }
                HStack(alignment: .firstTextBaseline) {
                    Text(symbols[i]).foregroundStyle(i == 1 || i == 2 ? Color(red: 0.75, green: 0.04, blue: 0.14) : .black)
                    Text(ranks.isEmpty ? "—" : ranks.map { $0 == "T" ? "10" : $0 }.joined(separator: "  "))
                        .foregroundStyle(.black)
                }
                .font(.system(.title2, design: .serif, weight: .semibold))
                .padding(8).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(red: 1, green: 0.99, blue: 0.94), in: RoundedRectangle(cornerRadius: 8))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(suits[i] + ", " + (ranks.isEmpty ? "void" : ranks.map(rankName).joined(separator: ", ")))
            }
        }.padding().background(felt, in: RoundedRectangle(cornerRadius: 18))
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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Deal \(number) · \(board.dealer.name) deals")
                        .font(.headline)
                    Text("Change seats to see the other hands in this deal.")
                    Picker("View hand", selection: $seat) {
                        ForEach(Seat.allCases, id: \.self) { position in
                            Text(position.name).tag(position)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: seat) { showEvaluation = false }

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
                    .buttonStyle(.bordered)
                    if showEvaluation {
                        EvaluationView(value: HandEvaluation(board[seat]))
                    }
                    Button {
                        showEvaluation = false
                        board = Deal.random(dealer: board.dealer.next)
                        number += 1
                    } label: {
                        Label("New deal", systemImage: "shuffle")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding().frame(maxWidth: 620)
            }
            .navigationTitle("Deal a hand")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}

private extension Suit {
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
            Text("Ace 4 · King 3 · Queen 2 · Jack 1")
            Divider()
            Text(value.isBalanced ? "Balanced" : "Unbalanced").font(.headline)
            Text("Longest first · " + value.shape.map { String($0) }.joined(separator: "–"))
            Text("Balanced shapes are 4–3–3–3, 4–4–3–2 and 5–3–3–2.")
                .font(.subheadline).foregroundStyle(.secondary)
            ForEach(value.suits, id: \.suit) { suit in
                let layout = textSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading))
                    : AnyLayout(HStackLayout())
                layout {
                    Text(suit.suit.name).bold()
                    Text(detail(suit))
                        .frame(maxWidth: .infinity, alignment: textSize.isAccessibilitySize ? .leading : .trailing)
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
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
