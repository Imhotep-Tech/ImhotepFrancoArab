import AppKit
import ImhotepFrancoArabKit
import SwiftUI

@MainActor
final class CandidatePanelState: ObservableObject {
    @Published var francoBuffer: String = ""
    @Published var candidates: [TransliterationCandidate] = []
    @Published var selectedIndex: Int = 0
    @Published var isEnglish: Bool = false
}

/// Floating, non-activating candidate HUD displayed directly below the writing cursor.
@MainActor
final class CandidatePanelController {
    private let panel: NSPanel
    private let state = CandidatePanelState()
    private var hostingView: NSHostingView<CandidateHUDView>!

    var onSelectIndex: ((Int) -> Void)?

    init() {
        let p = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 250, height: 140),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.level = .popUpMenu
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.ignoresMouseEvents = false
        p.hidesOnDeactivate = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        self.panel = p

        let view = CandidateHUDView(state: state) { [weak self] idx in
            self?.onSelectIndex?(idx)
        }
        let hosting = NSHostingView(rootView: view)
        self.hostingView = hosting
        p.contentView = hosting
    }

    func update(buffer: String, result: SuggestionResult, selectedIndex: Int) {
        state.francoBuffer = buffer
        state.candidates = result.candidates
        state.selectedIndex = selectedIndex
        state.isEnglish = result.isEnglish

        let fitting = hostingView.fittingSize
        let size = NSSize(width: max(220, fitting.width), height: max(64, fitting.height))
        let anchor = CaretLocator.caretAnchorPoint()
        let origin = CaretLocator.clampedOrigin(for: size, near: anchor)

        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        if !panel.isVisible {
            panel.orderFrontRegardless()
        }
    }

    func hide() {
        if panel.isVisible {
            panel.orderOut(nil)
        }
    }
}

private struct PyramidChevronAccent: Shape {
    let pointingUp: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        if pointingUp {
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        } else {
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        }
        return path
    }
}

private struct CandidateHUDView: View {
    @ObservedObject var state: CandidatePanelState
    let onTapCandidate: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header: live Franco buffer + mode pill
            HStack(spacing: 8) {
                PyramidChevronAccent(pointingUp: true)
                    .stroke(ImhotepTheme.gold, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    .frame(width: 14, height: 5)

                Text(state.francoBuffer)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundColor(ImhotepTheme.goldBright)
                    .lineLimit(1)

                Spacer(minLength: 8)

                Text(state.isEnglish ? "EN" : "عربي")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(state.isEnglish ? ImhotepTheme.sand : ImhotepTheme.navy)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        Capsule()
                            .fill(state.isEnglish ? ImhotepTheme.navyElevated : ImhotepTheme.gold)
                    )
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)

            Rectangle()
                .fill(ImhotepTheme.gold.opacity(0.35))
                .frame(height: 1)

            // Candidate list
            VStack(spacing: 2) {
                ForEach(Array(state.candidates.enumerated()), id: \.offset) { idx, cand in
                    let isSelected = idx == state.selectedIndex
                    Button {
                        onTapCandidate(idx)
                    } label: {
                        HStack(spacing: 8) {
                            Text("\(idx + 1)")
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundColor(isSelected ? ImhotepTheme.gold : ImhotepTheme.sand.opacity(0.75))
                                .frame(width: 14, alignment: .leading)

                            Spacer(minLength: 6)

                            Text(cand.text)
                                .font(.system(size: idx == 0 ? 16 : 15, weight: isSelected ? .semibold : .regular))
                                .foregroundColor(isSelected ? ImhotepTheme.ivory : ImhotepTheme.ivory.opacity(0.86))
                                .environment(\.layoutDirection, cand.source == "english" ? .leftToRight : .rightToLeft)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(isSelected ? ImhotepTheme.navyElevated : Color.clear)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(isSelected ? ImhotepTheme.gold.opacity(0.65) : Color.clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)

            // Subtle footer hint
            HStack(spacing: 10) {
                Text("Space ↵")
                Text("↑↓")
                Text("Esc EN")
                Spacer()
                Text("IMHOTEP")
                    .tracking(1.1)
                    .foregroundColor(ImhotepTheme.gold.opacity(0.75))
            }
            .font(.system(size: 9, weight: .medium))
            .foregroundColor(ImhotepTheme.sand.opacity(0.75))
            .padding(.horizontal, 10)
            .padding(.bottom, 6)
        }
        .frame(minWidth: 225, maxWidth: 290)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(ImhotepTheme.navy.opacity(0.97))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(ImhotepTheme.gold.opacity(0.55), lineWidth: 1)
        )
        .padding(4)
    }
}

/// Brief non-blocking HUD toast shown when toggling Franco-Arab mode ON or OFF.
@MainActor
final class StatusToastController {
    private var panel: NSPanel?
    private var hideWorkItem: DispatchWorkItem?

    func show(active: Bool) {
        hideWorkItem?.cancel()

        let view = HStack(spacing: 8) {
            PyramidChevronAccent(pointingUp: true)
                .stroke(active ? ImhotepTheme.gold : ImhotepTheme.sand, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                .frame(width: 14, height: 6)
            Text(active ? "Franco-Arab ON  ع" : "Franco-Arab OFF")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(active ? ImhotepTheme.goldBright : ImhotepTheme.sand)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            Capsule()
                .fill(ImhotepTheme.navy.opacity(0.95))
        )
        .overlay(
            Capsule()
                .stroke(active ? ImhotepTheme.gold : ImhotepTheme.sand.opacity(0.4), lineWidth: 1)
        )

        let hosting = NSHostingView(rootView: view)
        let size = hosting.fittingSize

        let screen = NSScreen.main ?? NSScreen.screens.first
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1200, height: 800)
        let origin = NSPoint(
            x: visible.midX - size.width / 2,
            y: visible.maxY - size.height - 28
        )

        let p = panel ?? {
            let newPanel = NSPanel(
                contentRect: NSRect(origin: origin, size: size),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            newPanel.level = .statusBar
            newPanel.isOpaque = false
            newPanel.backgroundColor = .clear
            newPanel.ignoresMouseEvents = true
            newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
            return newPanel
        }()

        p.contentView = hosting
        p.setFrame(NSRect(origin: origin, size: size), display: true)
        p.orderFrontRegardless()
        self.panel = p

        let item = DispatchWorkItem { [weak p] in
            p?.orderOut(nil)
        }
        hideWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: item)
    }
}
