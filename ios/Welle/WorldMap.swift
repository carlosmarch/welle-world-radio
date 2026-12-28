import SwiftUI

/* the world seen through a speaker grille: land as grille dots, stations as dots, the tuned one in orange */
struct WorldMap: View {
    @Environment(Radio.self) private var radio
    @State private var dragging = false
    static let grille = 7.0

    var body: some View {
        GeometryReader { geo in
            // read everything here so observation redraws the canvas when any of it changes
            let cam = radio.cam, k = radio.k, land = radio.land, stations = radio.stations
            let saved = radio.saved, tuned = radio.tuned
            Canvas { ctx, sz in
                guard k > 0 else { return }
                func proj(_ x: Double, _ y: Double) -> CGPoint {
                    CGPoint(x: (x - cam.x) * k + sz.width / 2, y: (y - cam.y) * k / 2 + sz.height / 2)
                }
                // the grille stays fixed to the screen; the land moves behind it
                if let land {
                    let g = Self.grille, r = g * 0.27
                    var p = Path()
                    var py = g / 2
                    while py < sz.height {
                        let wy = cam.y + (py - sz.height / 2) / (k / 2)
                        var px = g / 2
                        while px < sz.width {
                            if land.isLand(x: cam.x + (px - sz.width / 2) / k, y: wy) {
                                p.addEllipse(in: CGRect(x: px - r, y: py - r, width: 2 * r, height: 2 * r))
                            }
                            px += g
                        }
                        py += g
                    }
                    ctx.fill(p, with: .color(Tok.land))
                }
                let sr = k > 12288 ? 3.2 : k > 5120 ? 2.4 : 1.7
                var dots = Path()
                for s in stations {
                    let q = proj(s.x, s.y)
                    if q.x < -4 || q.y < -4 || q.x > sz.width + 4 || q.y > sz.height + 4 { continue }
                    dots.addEllipse(in: CGRect(x: q.x - sr, y: q.y - sr, width: 2 * sr, height: 2 * sr))
                }
                ctx.fill(dots, with: .color(Tok.dot))
                var rings = Path()
                for s in saved {
                    let q = proj(s.x, s.y), rr = sr + 3
                    rings.addEllipse(in: CGRect(x: q.x - rr, y: q.y - rr, width: 2 * rr, height: 2 * rr))
                }
                ctx.stroke(rings, with: .color(Tok.or), lineWidth: 1.5)
                if let t = tuned {
                    let q = proj(t.x, t.y), rr = sr + 1.5
                    ctx.fill(Path(ellipseIn: CGRect(x: q.x - rr, y: q.y - rr, width: 2 * rr, height: 2 * rr)), with: .color(Tok.or))
                }
            }
            // the beam: a faint orange line through the centre while tuning
            .overlay {
                Rectangle().fill(Tok.or.opacity(0.3)).frame(width: 2)
                    .opacity(radio.sliding || dragging ? 1 : 0)
                    .animation(.easeOut(duration: radio.sliding || dragging ? 0.15 : 0.35), value: radio.sliding || dragging)
                    .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { v in dragging = true; radio.mapDrag(v.translation) }
                    .onEnded { _ in dragging = false; radio.mapEnd(drag: true) }
            )
            .simultaneousGesture(
                MagnifyGesture()
                    .onChanged { v in radio.mapPinch(v.magnification) }
                    .onEnded { _ in radio.mapEnd(drag: false) }
            )
            .onAppear { radio.setMapSize(geo.size) }
            .onChange(of: geo.size) { _, s in radio.setMapSize(s) }
        }
        .clipped()
        .accessibilityElement()
        .accessibilityLabel("World map of radio stations. Drag to tune, pinch to zoom.")
    }
}
