import AppKit
import SwiftUI

/// Right side of the window: the numbered steps along a coloured line.
struct StepsPanel: View {
    @Environment(DuplexJob.self) private var job
    @Environment(AppSettings.self) private var settings
    @Binding var showTestPrint: Bool

    var body: some View {
        let plan = job.batchPlan(for: settings)
        let batches = job.batchCount(settings: settings)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    SectionTitle("Print in three steps", systemImage: "printer")
                        .padding(.bottom, batches > 1 ? 10 : 18)
                    if batches > 1 && job.hasDocument {
                        NoteView(systemImage: "square.stack.3d.up.fill", color: Brand.blue,
                                 text: "Batch \(job.batchesDone + 1) of \(batches): pages \(plan.firstPage)–\(plan.lastPage)."
                                    + (settings.pageOneOnTop
                                       ? " The last pages are printed first, so the finished pile ends up in order."
                                       : ""))
                            .padding(.bottom, 18)
                    }
                    ForEach(Step.allCases) { step in
                        StepRow(step: step,
                                state: state(of: step),
                                isLast: step == .done,
                                isAvailable: isAvailable(step, plan: plan),
                                summary: summary(of: step, plan: plan)) {
                            job.step = step
                        } content: {
                            StepContent(step: step, plan: plan, showTestPrint: $showTestPrint)
                        }
                        .id(step)
                    }
                }
                .padding(24)
            }
            .onChange(of: job.step) { _, newStep in
                withAnimation(.easeInOut(duration: 0.35)) {
                    proxy.scrollTo(newStep, anchor: .top)
                }
            }
        }
        .background(Color(nsColor: .underPageBackgroundColor).opacity(0.35))
        .animation(.spring(duration: 0.35), value: job.step)
    }

    private func state(of step: Step) -> StepState {
        if step == job.step { return .current }
        return step < job.step ? .done : .upcoming
    }

    private func isAvailable(_ step: Step, plan: DuplexPlan) -> Bool {
        guard job.hasDocument else { return step == .side1 }
        switch step {
        case .side1, .done: return true
        case .flip, .side2: return plan.needsSecondSide
        }
    }

    private func summary(of step: Step, plan: DuplexPlan) -> String {
        if job.hasDocument && !plan.needsSecondSide && (step == .flip || step == .side2) {
            return "Not needed for a one-page document"
        }
        switch step {
        case .side1: return plan.evenPagesFirst ? "The even pages: the backs" : "The odd pages: 1, 3, 5 …"
        case .flip: return "Turn the stack over and load it again"
        case .side2: return plan.evenPagesFirst ? "The odd pages, ending with page \(plan.firstPage)" : "The even pages, on the backs"
        case .done: return "Check your pages"
        }
    }
}

/// One step: a numbered badge on the coloured line, a title and, when
/// it is the current step, its full content.
enum StepState { case done, current, upcoming }

struct StepRow<Content: View>: View {

    let step: Step
    let state: StepState
    let isLast: Bool
    let isAvailable: Bool
    let summary: String
    let onSelect: () -> Void
    let content: Content

    init(step: Step, state: StepState, isLast: Bool, isAvailable: Bool, summary: String,
         onSelect: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.step = step
        self.state = state
        self.isLast = isLast
        self.isAvailable = isAvailable
        self.summary = summary
        self.onSelect = onSelect
        self.content = content()
    }

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Button(action: onSelect) {
                StepBadge(step: step, state: state)
            }
            .buttonStyle(.plain)
            .disabled(!isAvailable)
            .help("Go to “\(step.title)”")

            VStack(alignment: .leading, spacing: 14) {
                if state == .current {
                    header
                } else {
                    Button(action: onSelect) { header }
                        .buttonStyle(.plain)
                        .disabled(!isAvailable)
                }
                if state == .current && isAvailable {
                    content
                } else {
                    Text(summary)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(state == .current ? 18 : 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if state == .current {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor))
                        .shadow(color: step.color.opacity(0.25), radius: 12, y: 4)
                }
            }
            .overlay {
                if state == .current {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(step.color, lineWidth: 3)
                }
            }
            .padding(.bottom, isLast ? 0 : 22)
        }
        .background(alignment: .topLeading) {
            // The coloured line running down to the next step.
            if !isLast {
                Rectangle()
                    .fill(step.color)
                    .frame(width: 6)
                    .padding(.leading, 21)
                    .padding(.top, 40)
            }
        }
        .opacity(isAvailable ? (state == .upcoming ? 0.7 : 1) : 0.4)
    }

    private var header: some View {
        HStack {
            Text(step.title)
                .font(.title2.weight(.bold))
            Spacer()
            if state == .done {
                Text("Done")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
    }
}

struct StepBadge: View {
    let step: Step
    let state: StepState

    var body: some View {
        ZStack {
            Circle()
                .fill(state == .upcoming ? Color(nsColor: .windowBackgroundColor) : step.color)
            Circle()
                .strokeBorder(step.color, lineWidth: 4)
            if state == .done {
                Image(systemName: "checkmark")
                    .font(.title3.weight(.black))
                    .foregroundStyle(step.onColor)
            } else if step == .done {
                Image(systemName: "flag.checkered")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(state == .upcoming ? step.color : step.onColor)
            } else {
                Text(step.badge)
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                    .foregroundStyle(state == .upcoming ? step.color : step.onColor)
            }
        }
        .frame(width: 48, height: 48)
        .shadow(color: state == .current ? step.color.opacity(0.55) : .clear, radius: 8)
        .scaleEffect(state == .current ? 1.08 : 1)
    }
}

// MARK: - Step content

struct StepContent: View {
    let step: Step
    let plan: DuplexPlan
    @Binding var showTestPrint: Bool

    @Environment(DuplexJob.self) private var job
    @Environment(AppSettings.self) private var settings

    var body: some View {
        switch step {
        case .side1: side1
        case .flip: flip
        case .side2: side2
        case .done: done
        }
    }

    // Step 1

    @ViewBuilder
    private var side1: some View {
        HStack(alignment: .top, spacing: 16) {
            PrinterIllustration(accent: Brand.blue, label: "1")
            VStack(alignment: .leading, spacing: 8) {
                Text("Put plain A4 paper in the rear tray, print side facing you.")
                if job.hasDocument {
                    Group {
                        if plan.evenPagesFirst {
                            Text("Prints the even pages \(DuplexPlan.describe(plan.firstRun.compactMap(\.pageNumber))) on \(plan.firstRun.count.counted("sheet")). These are the backs; the odd pages go on the other side in step 3, so the stack finishes with page \(plan.firstPage) on top.")
                            if plan.addsBlankPage {
                                Text(plan.reverseSide2
                                     ? "Ends with a blank page, the back of page \(plan.lastPage)."
                                     : "Starts with a blank page, the back of page \(plan.lastPage).")
                            }
                            if plan.reverseSide2 {
                                Text("In reverse order (Reverse side 2 is on).")
                            }
                        } else {
                            Text("Prints the odd pages \(DuplexPlan.describe(plan.side1)) on \(plan.side1.count.counted("sheet")).")
                        }
                    }
                    .foregroundStyle(.secondary)
                } else {
                    Text("Add a document on the left first.")
                        .foregroundStyle(.secondary)
                }
            }
            .font(.title3)
            .fixedSize(horizontal: false, vertical: true)
        }
        if job.hasDocument && !plan.needsSecondSide {
            NoteView(systemImage: "info.circle.fill", color: Brand.blue,
                     text: "Only one page, so there's no side 2 to print.")
        }
        PrintControls(side: .one, step: .side1)
    }

    // Step 2

    @ViewBuilder
    private var flip: some View {
        FlipIllustration(topsUp: settings.side2TopsUp)
            .padding(.vertical, 4)

        VStack(alignment: .leading, spacing: 10) {
            instruction(1, "Wait for the last sheet, then take the stack from the front tray. Keep the sheets in the same order.")
            if plan.removeLastSheetBeforeSide2 {
                instruction(2, "Take out the sheet with page \(plan.lastPage) on it. It has no back, so it stays out.")
                    .foregroundStyle(.orange)
            }
            let offset = plan.removeLastSheetBeforeSide2 ? 1 : 0
            instruction(2 + offset, "Hold the stack upright with the printed side toward you and the tops pointing up.")
            if settings.side2TopsUp {
                instruction(3 + offset, "Turn it around, like turning the page of a book, so the printed side faces away from you. The tops still point up.")
            } else {
                instruction(3 + offset, "Tip it over forwards, so the printed side faces away from you and the tops point down.")
            }
            instruction(4 + offset, "Load it back in the rear tray just like that.")
        }
        .font(.title3)

        NoteView(systemImage: "hand.point.up.left.fill", color: Brand.red,
                 text: quickCheck)
        if settings.reloadMark {
            NoteView(systemImage: "arrowtriangle.up.fill", color: Brand.red,
                     text: "Each printed page has a small grey arrow in one corner, pointing at its top edge. Before loading, peek at the back of the stack: the arrows should point \(settings.side2TopsUp ? "up" : "down").")
        }

        Button {
            job.step = .side2
        } label: {
            Label("The stack is loaded", systemImage: "arrow.down.circle.fill")
        }
        .buttonStyle(BigButtonStyle(color: Brand.red))
        .keyboardShortcut(.return, modifiers: .command)
    }

    /// What the sheet printed first (now nearest the user) should look like.
    private var quickCheck: String {
        switch plan.firstRun.first {
        case .some(.page(let number)):
            return "Quick check: the sheet nearest you is blank, with page \(number) on its back."
        default:
            return "Quick check: the sheet nearest you is blank on both sides."
        }
    }

    private func instruction(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(number).")
                .fontWeight(.bold)
                .foregroundStyle(Brand.red)
                .frame(width: 24, alignment: .trailing)
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // Step 3

    @ViewBuilder
    private var side2: some View {
        HStack(alignment: .top, spacing: 16) {
            PrinterIllustration(accent: Brand.yellow, label: "2", paperFill: Brand.yellow.opacity(0.18))
            VStack(alignment: .leading, spacing: 8) {
                if plan.evenPagesFirst {
                    Text("Prints the odd pages \(DuplexPlan.describe(plan.secondRun.compactMap(\.pageNumber))) on the fronts, ending with page \(plan.firstPage).")
                    if settings.side2TopsUp {
                        Text("Stack loaded with the tops up (Tops up is on).")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("Prints the even pages \(DuplexPlan.describe(plan.side2.compactMap(\.pageNumber).sorted())) on the backs.")
                    Group {
                        if plan.addsBlankPage {
                            Text(plan.reverseSide2
                                 ? "Starts with a blank page, so the last sheet goes through too."
                                 : "Ends with a blank page, so the last sheet goes through too.")
                        }
                        if plan.reverseSide2 {
                            Text("In reverse order (Reverse side 2 is on).")
                        }
                        if settings.side2TopsUp {
                            Text("Stack loaded with the tops up (Tops up is on).")
                        }
                    }
                    .foregroundStyle(.secondary)
                }
            }
            .font(.title3)
            .fixedSize(horizontal: false, vertical: true)
        }
        if plan.removeLastSheetBeforeSide2 {
            NoteView(systemImage: "exclamationmark.triangle.fill", color: .orange,
                     text: "Make sure the sheet with page \(plan.lastPage) is out of the stack.")
        }
        PrintControls(side: .two, step: .side2)
    }

    // Done

    @ViewBuilder
    private var done: some View {
        let batches = job.batchCount(settings: settings)
        let moreBatches = job.hasMoreBatches(settings: settings)
        HStack(alignment: .center, spacing: 16) {
            DoneIllustration()
            VStack(alignment: .leading, spacing: 8) {
                Text(moreBatches ? "Batch \(job.batchesDone + 1) of \(batches) done" : "All done!")
                    .font(.title.weight(.bold))
                Text(doneText(batches: batches, moreBatches: moreBatches))
                    .font(.title3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        if job.isTestDocument {
            TroubleshootingPanel()
        }
        if moreBatches {
            Button {
                job.startNextBatch(settings: settings)
            } label: {
                Label("Print Next Batch", systemImage: "arrow.right.circle.fill")
            }
            .buttonStyle(BigButtonStyle(color: Brand.green))
            .keyboardShortcut(.return, modifiers: .command)
        }
        HStack(spacing: 12) {
            Button {
                job.restart()
            } label: {
                Label(batches > 1 ? "Start Over" : "Print Again", systemImage: "arrow.counterclockwise")
            }
            .buttonStyle(BigButtonStyle(color: moreBatches ? Color.secondary.opacity(0.35) : Brand.green,
                                        textColor: moreBatches ? .primary : .white))
            Button {
                job.clear()
            } label: {
                Label("New Document", systemImage: "doc.badge.plus")
            }
            .buttonStyle(BigButtonStyle(color: Color.secondary.opacity(0.35), textColor: .primary))
        }
    }
}

extension StepContent {
    func doneText(batches: Int, moreBatches: Bool) -> String {
        if !plan.needsSecondSide && batches == 1 {
            return "Take your page from the front tray."
        }
        guard plan.evenPagesFirst || !plan.needsSecondSide else {
            return batches > 1
                ? "Take the stack from the front tray and keep it separate from the other batches. Turn each batch over so its first page is on top, then stack them in order."
                : "Take the stack from the front tray. If page 1 isn't on top, turn the whole stack over."
        }
        if batches == 1 {
            return "Take the stack from the front tray. Page 1 is on top, with the pages in order."
        }
        if moreBatches {
            return "Take the stack (pages \(plan.firstPage)–\(plan.lastPage)) from the front tray and put it face up on top of the finished pile. Then print the next batch."
        }
        return "Take the stack from the front tray and put it face up on top of the pile. Page 1 is now on top, with every page in order."
    }
}

private extension SideSlot {
    var pageNumber: Int? {
        if case .page(let number) = self { return number }
        return nil
    }
}

/// The big Print button, Save PDF and the print dialog toggle.
struct PrintControls: View {
    let side: PrintSide
    let step: Step

    @Environment(DuplexJob.self) private var job
    @Environment(AppSettings.self) private var settings
    @Environment(PrinterStore.self) private var printers

    var body: some View {
        @Bindable var settings = settings
        VStack(alignment: .leading, spacing: 12) {
            Button {
                job.printSide(side, settings: settings, printerName: printers.selected)
            } label: {
                Label("Print Side \(side.number)", systemImage: "printer.fill")
            }
            .buttonStyle(BigButtonStyle(color: step.color, textColor: step.onColor))
            .keyboardShortcut("p", modifiers: .command)
            .disabled(!job.hasDocument || printers.names.isEmpty)

            HStack {
                Button {
                    job.save(side, settings: settings)
                } label: {
                    Label("Save Side \(side.number) PDF…", systemImage: "square.and.arrow.down")
                }
                .disabled(!job.hasDocument)
                Spacer()
                Toggle("Show print dialog", isOn: $settings.showPrintDialog)
                    .toggleStyle(.switch)
                    .help("Off: print straight to the printer at actual size on A4")
            }
            .controlSize(.large)

            if printers.names.isEmpty {
                NoteView(systemImage: "exclamationmark.triangle.fill", color: .orange,
                         text: "No printer found. Add your Canon G3020 in System Settings > Printers & Scanners.")
                HStack {
                    Button("Open Printers & Scanners") { PrinterStore.openSystemSettings() }
                    Button("Look Again") { printers.refresh(settings: settings) }
                }
            } else if let name = printers.selected {
                Label("Printer: \(name)", systemImage: "printer")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
