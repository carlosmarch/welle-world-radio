import SwiftUI

/* the control panel: Random · Previous · Play/Pause · Next · Lock.
   the handle is always visible at the bottom; dragging up reveals the full row */
struct Deck: View {
    @Environment(Radio.self) private var radio
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGFloat = 0
    @State private var isDragging = false

    private let openH: CGFloat = 108
    private let gripH: CGFloat = 36

    var body: some View {
        let open = radio.deckOpen
        let isLocked = radio.locked

        VStack(spacing: 0) {
            // handle — always visible
            grip(locked: isLocked)

            // controls — visible when open
            if open {
                controls
                    .padding(.bottom, 8)
                    .transition(reduceMotion
                        ? .opacity
                        : .asymmetric(insertion: .push(from: .bottom).combined(with: .opacity),
                                      removal: .push(from: .top).combined(with: .opacity)))
            }
        }
        .background {
            // fill the whole panel plus the safe-area strip below
            Tok.bg
                .shadow(color: .black.opacity(isLocked ? 0 : 0.07), radius: 12, x: 0, y: -4)
                .overlay(alignment: .top) {
                    // orange accent line when locked
                    if isLocked {
                        Tok.or.frame(height: 2)
                            .transition(.opacity)
                    }
                }
                .ignoresSafeArea(edges: .bottom)
        }
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.3, dampingFraction: 0.75), value: open)
        .animation(.easeOut(duration: 0.2), value: isLocked)
    }

    // the visible drag handle
    @MainActor private func grip(locked: Bool) -> some View {
        HStack {
            Capsule()
                .fill(locked ? Tok.or : Tok.line)
                .frame(width: 32, height: 4)
        }
        .frame(maxWidth: .infinity, minHeight: gripH)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 8)
                .onChanged { v in
                    isDragging = true
                    dragOffset = v.translation.height
                }
                .onEnded { v in
                    isDragging = false
                    dragOffset = 0
                    let shouldOpen = v.translation.height < -20 || (radio.deckOpen && v.translation.height < 20)
                    radio.deckOpen = shouldOpen
                }
        )
        .onTapGesture { radio.deckOpen.toggle() }
        .accessibilityLabel(radio.deckOpen ? "Close controls" : "Open controls")
        .accessibilityAddTraits(.isButton)
    }

    @MainActor @ViewBuilder private var controls: some View {
        HStack(alignment: .center, spacing: 0) {
            // Random
            CtrlBtn(systemName: "shuffle", label: "Random") {
                radio.randomStation()
            }

            // Previous
            CtrlBtn(systemName: "backward.end.fill", label: "Previous") {
                radio.step(-1)
            }

            // Play / Pause (the main button — larger)
            Button { radio.togglePause() } label: {
                ZStack {
                    Circle().fill(Tok.ink)
                    Glyph(kind: radio.on && !radio.paused ? .pause : .play)
                        .fill(Tok.bg)
                        .frame(width: 20, height: 20)
                }
                .frame(width: 60, height: 60)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(radio.on && !radio.paused ? "Pause" : "Play")
            .padding(.horizontal, 4)

            // Next
            CtrlBtn(systemName: "forward.end.fill", label: "Next") {
                radio.step(1)
            }

            // Lock
            lockBtn
        }
        .padding(.horizontal, 20)
    }

    @MainActor private var lockBtn: some View {
        let isLocked = radio.locked
        // needle is on a station different from what's playing → show "Tune"
        let onDiff = isLocked && radio.tuned != radio.lockedStation

        return Button {
            if onDiff { radio.tuneLocked() }
            else { radio.toggleLock() }
        } label: {
            VStack(spacing: 3) {
                ZStack {
                    if isLocked {
                        Circle()
                            .fill(Tok.or.opacity(0.12))
                            .frame(width: 44, height: 44)
                    }
                    Image(systemName: isLocked ? "lock.fill" : "lock.open")
                        .font(.system(size: 18))
                        .foregroundStyle(isLocked ? Tok.or : Tok.ink)
                }
                .frame(width: 44, height: 44)
                // play badge when needle is elsewhere
                .overlay(alignment: .topTrailing) {
                    if onDiff {
                        Circle().fill(Tok.or)
                            .frame(width: 8, height: 8)
                            .offset(x: 1, y: -1)
                            .transition(.scale.combined(with: .opacity))
                    }
                }

                Text(onDiff ? "Tune" : (isLocked ? "Locked" : "Lock"))
                    .font(.inter(10, .medium))
                    .foregroundStyle(isLocked ? Tok.or : Tok.mute)
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .animation(.easeOut(duration: 0.15), value: isLocked)
        .animation(.easeOut(duration: 0.15), value: onDiff)
        .accessibilityLabel(onDiff ? "Tune to current station and unlock" : (isLocked ? "Unlock" : "Lock the station"))
    }
}

private struct CtrlBtn: View {
    let systemName: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 20))
                .foregroundStyle(Tok.ink)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(label)
    }
}
