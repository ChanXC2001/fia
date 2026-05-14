import SwiftUI

/// Phase 6A.4 — The visual heart of the Season Globe. Renders ~2900
/// continent dots + 22 race markers using SwiftUI `Canvas`, projected via
/// `SphericalProjection`. Auto-spins, accepts drag, honours Reduce Motion.
///
/// Designed for a 400–520pt diameter at 60fps on iPhone 12 and above.
///
/// Colour philosophy — adaptive Liquid Glass:
/// * Light mode: dots painted with `.primary.opacity(...)` so the system
///   handles dark-mode flip without code changes.
/// * Markers driven by `PTColor` semantic tokens (primary / live / amber /
///   tertiary), so the team palette and brand identity stay coherent.
/// * Backside is *not drawn* (cull at z ≤ 0) — the front hemisphere alone
///   reads as a sphere thanks to the centre-bright radial sphere fill.
struct GlobeRendererView: View {
    var markers: [GlobeRaceMarker]
    @Binding var selectedRaceId: String?
    var diameter: CGFloat
    /// Optional override for the dot cloud. Defaults to the bundled shared
    /// data so most callers pass nothing.
    var dotData: DotGlobeData
    /// Phase 6A.16 — Whether to paint great-circle arcs connecting the 22
    /// rounds in chronological order. Disabled in the mini-globe variant
    /// (Phase 6B) to reduce clutter at small diameters.
    var showsRouteArcs: Bool
    /// Phase 6A.15 — Optional override for the "tap-already-selected →
    /// navigate" callback. When `nil`, falls back to the environment's
    /// `openDestination` action with `.race(id)`.
    var onNavigate: ((String) -> Void)?
    /// Phase 6B — When `true`, a single tap on any marker selects it AND
    /// fires `onNavigate` immediately (mini-globe semantics — there's no
    /// intermediate "selected race card" to read). Defaults to `false`,
    /// preserving the full-globe two-tap behaviour (Phase 6A.15).
    var singleTapNavigate: Bool

    /// External viewport binding. Owned by the host so it can call `focus()`
    /// from the strip card without going through callbacks.
    @Bindable var viewport: GlobeViewport

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openDestination) private var openDestination

    @State private var dragStartYaw: Double = 0
    @State private var dragStartPitch: Double = 0
    @State private var isDragging: Bool = false
    @State private var isPinching: Bool = false
    @State private var pinchStartZoom: Double = 1.0
    @State private var lastFrameDate: Date?
    /// Phase 6E #8 — When the renderer first appears we play a 1.7 s
    /// "trace" animation that draws the season's 21 arcs from R01 to R22.
    @State private var arcTraceStart: Date?
    /// Phase 6E #7 — Wall-clock time of the most recent selection, used to
    /// drive a brief "bounce" scale on the freshly-selected marker.
    @State private var selectionTickAt: Date?

    init(markers: [GlobeRaceMarker],
         selectedRaceId: Binding<String?>,
         diameter: CGFloat = 320,
         dotData: DotGlobeData = .shared,
         viewport: GlobeViewport,
         showsRouteArcs: Bool = true,
         onNavigate: ((String) -> Void)? = nil,
         singleTapNavigate: Bool = false) {
        self.markers = markers
        self._selectedRaceId = selectedRaceId
        self.diameter = diameter
        self.dotData = dotData
        self.viewport = viewport
        self.showsRouteArcs = showsRouteArcs
        self.onNavigate = onNavigate
        self.singleTapNavigate = singleTapNavigate
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: reduceMotion && !isDragging)) { context in
            Canvas { gc, size in
                let now = context.date
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                // Phase 6F #11 — Apply pinch zoom to the rendering radius.
                let baseRadius = min(size.width, size.height) / 2 - 2
                let radius = baseRadius * CGFloat(viewport.zoom)

                paintSphereBackdrop(into: &gc, center: center, radius: radius)
                paintLandDots(into: &gc, center: center, radius: radius)
                if showsRouteArcs {
                    paintRouteArcs(into: &gc, center: center, radius: radius,
                                   now: now, traceStart: arcTraceStart)
                }
                paintMarkers(into: &gc, center: center, radius: radius,
                             now: now, selectionTickAt: selectionTickAt)
                paintSelectionRing(into: &gc, center: center, radius: radius)
            }
            .frame(width: diameter, height: diameter)
            // Drag rotates, pinch zooms. `simultaneously` so a two-finger
            // gesture can still rotate the lead finger's component.
            .gesture(dragGesture.simultaneously(with: zoomGesture))
            .onTapGesture { location in
                handleTap(at: location, canvasSize: CGSize(width: diameter, height: diameter))
            }
            // Drive auto-spin outside the Canvas closure so we never mutate
            // state during draw. `onChange(of:)` fires once per TimelineView
            // tick — exactly what we want.
            .onChange(of: context.date) { _, newDate in
                advanceAutoSpinIfNeeded(at: newDate)
            }
            // Phase 6D #5 — Tactile feedback on selection / navigation so
            // tapping markers feels like flipping a switch, not poking glass.
            .sensoryFeedback(.selection, trigger: selectedRaceId)
            .accessibilityLabel("2026 赛季环球路线图")
            .accessibilityValue(selectedAccessibilityValue)
            // Phase 6E #8 — Start the arc trace on first appear.
            .onAppear {
                if arcTraceStart == nil { arcTraceStart = Date() }
            }
            // Phase 6E #7 — Record a selection tick so we can bounce the
            // freshly-selected marker for ~280 ms.
            .onChange(of: selectedRaceId) { _, _ in
                selectionTickAt = Date()
            }
        }
    }

    private func advanceAutoSpinIfNeeded(at now: Date) {
        guard !reduceMotion, !isDragging else {
            lastFrameDate = now
            return
        }
        defer { lastFrameDate = now }
        guard let last = lastFrameDate else { return }
        let dt = now.timeIntervalSince(last)
        guard dt > 0, dt < 0.5 else { return }
        viewport.advance(by: dt)
    }

    // MARK: - Sphere backdrop

    private func paintSphereBackdrop(into gc: inout GraphicsContext,
                                     center: CGPoint, radius: CGFloat) {
        let rect = CGRect(x: center.x - radius, y: center.y - radius,
                          width: radius * 2, height: radius * 2)
        let sphere = Path(ellipseIn: rect)
        // Outer soft halo
        let halo = Path(ellipseIn: rect.insetBy(dx: -8, dy: -8))
        gc.fill(halo, with: .radialGradient(
            Gradient(stops: [
                .init(color: PTColor.primary.opacity(haloInnerAlpha), location: 0.85),
                .init(color: PTColor.primary.opacity(0), location: 1.0),
            ]),
            center: center,
            startRadius: radius * 0.9,
            endRadius: radius + 8
        ))
        // Sphere fill — subtle radial darkening toward the edge for depth.
        gc.fill(sphere, with: .radialGradient(
            Gradient(stops: [
                .init(color: sphereCenterColor, location: 0.0),
                .init(color: sphereCenterColor, location: 0.6),
                .init(color: sphereEdgeColor, location: 1.0),
            ]),
            center: CGPoint(x: center.x - radius * 0.15, y: center.y - radius * 0.18),
            startRadius: 0,
            endRadius: radius * 1.1
        ))
    }

    // MARK: - Land dots

    private func paintLandDots(into gc: inout GraphicsContext,
                               center: CGPoint, radius: CGFloat) {
        let yaw = viewport.yaw
        let pitch = viewport.pitch
        let dotR: CGFloat = max(0.9, radius / 220)  // ~1.5pt for a 320 globe

        // Single colour, alpha varies by depth → cheaper than per-dot shading.
        let baseColor = landDotColor

        // Phase 6E #9 — Iterate pre-projected unit vectors; only the
        // rotation matrix multiply runs per frame, not sin/cos.
        for v in dotData.unitVectors {
            let r = SphericalProjection.rotate(v, yaw: yaw, pitch: pitch)
            if r.z <= 0 { continue }  // backface cull
            let screen = SphericalProjection.project(rotated: r, center: center, radius: Double(radius))
            // Depth fade: dots near the limb fade out to suggest curvature.
            let alpha = 0.30 + 0.70 * r.z  // 0.30..1.00
            let rect = CGRect(x: screen.x - dotR, y: screen.y - dotR,
                              width: dotR * 2, height: dotR * 2)
            gc.fill(Path(ellipseIn: rect),
                    with: .color(baseColor.opacity(alpha)))
        }
    }

    // MARK: - Race markers

    private func paintMarkers(into gc: inout GraphicsContext,
                              center: CGPoint, radius: CGFloat,
                              now: Date, selectionTickAt: Date?) {
        let yaw = viewport.yaw
        let pitch = viewport.pitch
        // Phase 0..1 over 1.6s for pulses.
        let phase = (now.timeIntervalSince1970.truncatingRemainder(dividingBy: 1.6)) / 1.6

        // Pre-compute visible markers + screen projection so two passes share
        // the work (Phase 6A.9): first pass dots, second pass labels with
        // priority-based collision rejection.
        var visible: [(marker: GlobeRaceMarker, screen: CGPoint, depth: Double)] = []
        visible.reserveCapacity(markers.count)
        for marker in markers {
            let v = SphericalProjection.unitVector(
                latitudeDegrees: marker.latitude,
                longitudeDegrees: marker.longitude
            )
            let r = SphericalProjection.rotate(v, yaw: yaw, pitch: pitch)
            if r.z <= 0 { continue }
            let screen = SphericalProjection.project(rotated: r, center: center, radius: Double(radius))
            visible.append((marker, screen, r.z))
        }

        // Phase 6E #7 — Bounce scale for the freshly-selected marker.
        // Maps elapsed since selection 0→1 over 280 ms to a scale curve
        // that peaks at ~1.6× then settles to 1.0.
        let bounceForId: String?
        let bounceScale: CGFloat
        if let id = selectedRaceId, let tick = selectionTickAt {
            let dt = now.timeIntervalSince(tick)
            if dt >= 0, dt < 0.28 {
                let t = dt / 0.28   // 0..1
                // ease-out overshoot: 1 + 0.6 × (1 − t)^2 × sin(π t × 1.5)
                bounceScale = CGFloat(1.0 + 0.6 * (1.0 - t) * (1.0 - t) * sin(.pi * t * 1.5))
                bounceForId = id
            } else {
                bounceScale = 1
                bounceForId = nil
            }
        } else {
            bounceScale = 1
            bounceForId = nil
        }

        // Pass 1 — dots (in stable order so painter's algorithm is consistent).
        for entry in visible {
            let scale: CGFloat = (entry.marker.id == bounceForId) ? bounceScale : 1
            paintMarker(into: &gc, marker: entry.marker, at: entry.screen,
                        depth: entry.depth, phase: phase, extraScale: scale)
        }

        // Pass 2 — round-number labels with priority + overlap rejection.
        paintMarkerLabels(into: &gc, visible: visible,
                          canvasCenter: center, canvasRadius: radius)
    }

    /// Phase 6A.9 — Place "R05" labels above each visible marker.
    /// Phase 6A.11 — Absorb collided non-hero markers into the winning chip
    /// so the chip text becomes "R06–R10" (contiguous range) or "R06 +3".
    /// Phase 6A.12 — When a marker sits near the limb, shift its chip toward
    /// globe centre and emit a leader line back to the dot.
    ///
    /// Priority: selected > live > next > upcoming. `.done` markers carry
    /// no label unless they are the selected one (6A.10).
    private func paintMarkerLabels(into gc: inout GraphicsContext,
                                   visible: [(marker: GlobeRaceMarker,
                                              screen: CGPoint,
                                              depth: Double)],
                                   canvasCenter: CGPoint,
                                   canvasRadius: CGFloat) {
        let prioritised = visible.sorted { lhs, rhs in
            let lp = lhs.marker.labelPriority(isSelected: lhs.marker.id == selectedRaceId)
            let rp = rhs.marker.labelPriority(isSelected: rhs.marker.id == selectedRaceId)
            return lp > rp
        }

        // Pass 1 — collect placements with collision absorption + leader lines.
        var placements: [LabelPlacement] = []
        for entry in prioritised {
            let marker = entry.marker
            let isSelected = marker.id == selectedRaceId
            if !marker.carriesLabel && !isSelected { continue }
            let isHero = isSelected || marker.tier.isLabelHero
            let layout = chipLayout(for: marker, dot: entry.screen, isHero: isHero,
                                    canvasCenter: canvasCenter, canvasRadius: canvasRadius)

            // Collision pass: non-hero chips that overlap an already-placed
            // chip get absorbed into it. Hero chips always paint.
            if !isHero,
               let absorbingIdx = placements.firstIndex(where: { $0.rect.intersects(layout.rect) }) {
                placements[absorbingIdx].absorbed.append(marker)
                continue
            }
            placements.append(LabelPlacement(
                marker: marker,
                isSelected: isSelected,
                isHero: isHero,
                depth: entry.depth,
                dot: entry.screen,
                center: layout.center,
                rect: layout.rect,
                leaderFrom: layout.leaderFrom,
                absorbed: []
            ))
        }

        // Pass 2 — actually paint chips and leader lines.
        for p in placements {
            if let leader = p.leaderFrom {
                paintLeaderLine(into: &gc, from: leader, to: p.center,
                                color: MarkerStyle.style(for: p.marker).color,
                                depth: p.depth)
            }
            paintLabelChip(into: &gc,
                           text: p.displayLabel,
                           center: p.center,
                           marker: p.marker,
                           depth: p.depth,
                           isHero: p.isHero,
                           isCluster: !p.absorbed.isEmpty)
        }
    }

    /// Phase 6A.12 — Compute where the chip should sit relative to the dot,
    /// accounting for proximity to the globe limb. Returns chip centre,
    /// chip rect, and an optional `leaderFrom` (the dot, when the chip was
    /// pulled inward).
    private func chipLayout(for marker: GlobeRaceMarker,
                            dot: CGPoint,
                            isHero: Bool,
                            canvasCenter: CGPoint,
                            canvasRadius: CGFloat) -> (center: CGPoint, rect: CGRect, leaderFrom: CGPoint?) {
        // Phase 6D #3 — Bumped 14→16 / 7→8 so two non-hero chips don't end
        // up tangent (R05 + R20 were touching at 5.5" portrait).
        let halfW: CGFloat = 16
        let halfH: CGFloat = 8

        let cx = canvasCenter.x
        let cy = canvasCenter.y
        let radius = canvasRadius

        let dx = dot.x - cx
        let dy = dot.y - cy
        let dist = sqrt(dx * dx + dy * dy)
        let edgeRatio = radius > 0 ? dist / radius : 0

        let center: CGPoint
        let leaderFrom: CGPoint?
        if edgeRatio > 0.78 {
            // Edge: shift chip toward globe centre along the radial line.
            let pullback: CGFloat = 26 + (edgeRatio - 0.78) * 120
            let newDist = max(dist - pullback, dist * 0.55)
            let scale = newDist / max(dist, 0.001)
            center = CGPoint(x: cx + dx * scale, y: cy + dy * scale)
            leaderFrom = dot
        } else {
            // Inside: chip sits just above the dot.
            let offsetY: CGFloat = isHero ? -14 : -11
            center = CGPoint(x: dot.x, y: dot.y + offsetY)
            leaderFrom = nil
        }
        let rect = CGRect(x: center.x - halfW, y: center.y - halfH,
                          width: halfW * 2, height: halfH * 2)
        return (center, rect, leaderFrom)
    }

    /// Phase 6A.12 — Subtle radial-color line from a marker dot to its chip.
    /// Faded so the line reads as a hint, not a noise source.
    private func paintLeaderLine(into gc: inout GraphicsContext,
                                 from start: CGPoint,
                                 to end: CGPoint,
                                 color: Color,
                                 depth: Double) {
        var path = Path()
        path.move(to: start)
        path.addLine(to: end)
        let alpha = 0.35 + 0.35 * depth   // 0.35..0.70
        gc.stroke(path,
                  with: .color(color.opacity(alpha)),
                  lineWidth: 0.8)
    }

    /// Render a single label as a tiny rounded-rect chip with the marker's
    /// status colour. White ring for hero labels so they pop on the blue
    /// globe in light mode and the deep navy in dark mode.
    /// Cluster chips (Phase 6A.11) get a second outline to signal multiplicity.
    private func paintLabelChip(into gc: inout GraphicsContext,
                                text: String,
                                center: CGPoint,
                                marker: GlobeRaceMarker,
                                depth: Double,
                                isHero: Bool,
                                isCluster: Bool) {
        let style = MarkerStyle.style(for: marker)
        let fontSize: CGFloat = isHero ? 11 : 9.5
        let depthAlpha = 0.55 + 0.45 * depth
        let chipColor = style.color.opacity(depthAlpha)

        // Resolve text first so we can size the chip exactly.
        var resolved = gc.resolve(
            Text(text)
                .font(.system(size: fontSize, weight: .heavy, design: .rounded))
                .foregroundStyle(chipForeground(isHero: isHero))
        )
        resolved.shading = .color(chipForeground(isHero: isHero))
        let textSize = resolved.measure(in: CGSize(width: 80, height: 30))
        let padH: CGFloat = isHero ? 6 : 5
        let padV: CGFloat = isHero ? 2.5 : 2
        let chipRect = CGRect(
            x: center.x - textSize.width / 2 - padH,
            y: center.y - textSize.height / 2 - padV,
            width: textSize.width + padH * 2,
            height: textSize.height + padV * 2
        )
        let corner: CGFloat = chipRect.height / 2
        let chipPath = Path(roundedRect: chipRect, cornerRadius: corner)

        gc.fill(chipPath, with: .color(chipColor.opacity(isHero ? 0.92 : 0.82)))
        if isHero {
            gc.stroke(chipPath,
                      with: .color(Color.white.opacity(0.55)),
                      lineWidth: 0.6)
        }
        if isCluster {
            // Concentric outer ring 1.5pt outside the chip — signals
            // "this chip absorbs more rounds than its primary label".
            let outerRect = chipRect.insetBy(dx: -2, dy: -2)
            let outerPath = Path(roundedRect: outerRect, cornerRadius: outerRect.height / 2)
            gc.stroke(outerPath,
                      with: .color(chipColor.opacity(0.55)),
                      lineWidth: 0.6)
        }
        gc.draw(resolved, at: center, anchor: .center)
    }

    /// White text inside coloured chips reads cleanly on both blue (light)
    /// and navy (dark) backgrounds without needing per-mode branching.
    private func chipForeground(isHero: Bool) -> Color {
        .white.opacity(isHero ? 1.0 : 0.95)
    }

    /// Phase 6A.11 — Carrier for a single placed chip; mutates `absorbed`
    /// after construction to record collided markers that got folded in.
    private struct LabelPlacement {
        let marker: GlobeRaceMarker
        let isSelected: Bool
        let isHero: Bool
        let depth: Double
        let dot: CGPoint
        let center: CGPoint
        let rect: CGRect
        let leaderFrom: CGPoint?
        var absorbed: [GlobeRaceMarker]

        /// Final chip text. Behaviour:
        /// * If nothing absorbed and this is a *selected* done race with a
        ///   known winner driver code, returns "R03·ANT" (Phase 6A.18 —
        ///   "memory anchor" treatment).
        /// * Sprint weekends get a ⚡ suffix (Phase 6D #4) so users can
        ///   distinguish them at a glance without opening the card.
        /// * Otherwise the bare round label ("R06"), the contiguous range
        ///   ("R06–R10") when absorbed rounds are contiguous, or the
        ///   fallback "R06 +N".
        var displayLabel: String {
            let sprintSuffix = (absorbed.isEmpty && marker.isSprint) ? "⚡" : ""
            if absorbed.isEmpty,
               isSelected,
               marker.tier == .done,
               let code = marker.winnerDriverCode {
                return "\(marker.roundLabel)·\(code)\(sprintSuffix)"
            }
            if absorbed.isEmpty { return marker.roundLabel + sprintSuffix }
            let rounds = ([marker.round] + absorbed.map(\.round)).sorted()
            if let first = rounds.first, let last = rounds.last,
               last - first + 1 == rounds.count {
                return "R\(String(format: "%02d", first))–R\(String(format: "%02d", last))"
            }
            return "\(marker.roundLabel) +\(absorbed.count)"
        }
    }


    // MARK: - Route arcs (Phase 6A.16)

    /// Draw great-circle arcs connecting consecutive rounds (R01→R02→…→R22)
    /// to evoke a "season route" / flight-path aesthetic. Arcs are lifted
    /// slightly above the sphere surface (radius × 1.04) so they read as
    /// trajectories rather than as drawings on the ground.
    ///
    /// Each arc segment is culled when both endpoints are on the back
    /// hemisphere; partial arcs that cross the limb fade out naturally
    /// because their visible segments shrink.
    private func paintRouteArcs(into gc: inout GraphicsContext,
                                center: CGPoint, radius: CGFloat,
                                now: Date, traceStart: Date?) {
        let sorted = markers.sorted { $0.round < $1.round }
        guard sorted.count >= 2 else { return }
        let liftedRadius = Double(radius) * 1.04
        let segments = 28
        let total = sorted.count - 1

        // Phase 6E #8 — Trace each arc in sequence over 1.7 s total. Each
        // arc gets total/N seconds; within its window the segments draw
        // proportionally. After the full duration, every arc paints in full.
        let traceDuration: Double = 1.7
        let elapsed: Double
        if let traceStart {
            elapsed = max(0, now.timeIntervalSince(traceStart))
        } else {
            elapsed = .infinity
        }
        let traceProgress = min(1.0, elapsed / traceDuration)  // 0..1

        for i in 0..<total {
            // Each arc owns the window [i/total, (i+1)/total] in 0..1.
            let arcStart = Double(i) / Double(total)
            let arcEnd = Double(i + 1) / Double(total)
            if traceProgress < arcStart { continue }  // not yet
            let local: Double
            if traceProgress >= arcEnd {
                local = 1.0   // fully drawn
            } else {
                local = (traceProgress - arcStart) / (arcEnd - arcStart)
            }
            let a = sorted[i]
            let b = sorted[i + 1]
            paintGreatCircleArc(into: &gc,
                                fromLat: a.latitude, fromLng: a.longitude,
                                toLat: b.latitude,   toLng: b.longitude,
                                color: arcColor(for: b),
                                center: center,
                                liftedRadius: liftedRadius,
                                segments: segments,
                                drawFraction: local)
        }
    }

    private func paintGreatCircleArc(into gc: inout GraphicsContext,
                                     fromLat: Double, fromLng: Double,
                                     toLat: Double, toLng: Double,
                                     color: Color,
                                     center: CGPoint,
                                     liftedRadius: Double,
                                     segments: Int,
                                     drawFraction: Double = 1.0) {
        let yaw = viewport.yaw
        let pitch = viewport.pitch
        let a = SphericalProjection.unitVector(latitudeDegrees: fromLat, longitudeDegrees: fromLng)
        let b = SphericalProjection.unitVector(latitudeDegrees: toLat,   longitudeDegrees: toLng)
        let dot = max(-1.0, min(1.0, a.x * b.x + a.y * b.y + a.z * b.z))
        let omega = acos(dot)
        // Degenerate (same point): skip.
        guard omega > 1e-6 else { return }
        let sinOmega = sin(omega)

        // Build screen-space polyline; segment culled if either endpoint is
        // on the back hemisphere after rotation. Phase 6E #8 — only step
        // up to `drawFraction` of the arc so the trace animation can draw
        // partial segments during the season-route reveal.
        var prev: (point: CGPoint, depth: Double)?
        let endIndex = max(1, min(segments, Int((Double(segments) * drawFraction).rounded(.up))))
        for i in 0...endIndex {
            let baseT = Double(i) / Double(segments)
            let t = min(baseT, drawFraction)
            // slerp(a, b, t)
            let wa = sin((1 - t) * omega) / sinOmega
            let wb = sin(t * omega) / sinOmega
            let v = SIMD3<Double>(a.x * wa + b.x * wb,
                                  a.y * wa + b.y * wb,
                                  a.z * wa + b.z * wb)
            let rotated = SphericalProjection.rotate(v, yaw: yaw, pitch: pitch)
            if rotated.z <= 0 {
                prev = nil
                continue
            }
            let screen = SphericalProjection.project(rotated: rotated,
                                                     center: center,
                                                     radius: liftedRadius)
            if let p = prev {
                var seg = Path()
                seg.move(to: p.point)
                seg.addLine(to: screen)
                let avgDepth = (p.depth + rotated.z) / 2
                let alpha = 0.18 + 0.40 * avgDepth   // 0.18..0.58
                gc.stroke(seg,
                          with: .color(color.opacity(alpha)),
                          style: StrokeStyle(lineWidth: 1.0, lineCap: .round))
            }
            prev = (screen, rotated.z)
        }
    }

    /// Arc colour: amber for upcoming, primary for next/live, very faded
    /// gray for done segments. Following the colour of the *destination*
    /// marker so an arc into a future race "lights up".
    private func arcColor(for destination: GlobeRaceMarker) -> Color {
        switch destination.tier {
        case .live, .next:    return PTColor.primary
        case .upcomingLater:  return PTColor.amber
        case .done:           return PTColor.textTertiary.opacity(0.5)
        }
    }

    private func paintMarker(into gc: inout GraphicsContext,
                             marker: GlobeRaceMarker,
                             at screen: CGPoint,
                             depth: Double,
                             phase: Double,
                             extraScale: CGFloat = 1) {
        let baseStyle = MarkerStyle.style(for: marker)
        let style = MarkerStyle(color: baseStyle.color,
                                 size: baseStyle.size * extraScale)
        let depthAlpha = 0.55 + 0.45 * depth
        let inner = style.color.opacity(depthAlpha)

        // Pulse: scale 1.0..1.6, alpha 0.4..0.0
        if marker.pulses {
            let p = phase  // 0..1
            let pulseScale = 1.0 + 1.4 * p
            let pulseAlpha = 0.50 * (1.0 - p)
            let pulseR = style.size * pulseScale
            let pulseRect = CGRect(x: screen.x - pulseR, y: screen.y - pulseR,
                                   width: pulseR * 2, height: pulseR * 2)
            gc.fill(Path(ellipseIn: pulseRect),
                    with: .color(style.color.opacity(pulseAlpha)))
        }

        // Soft outer glow (also helps light-mode dots read against blue sphere).
        let glowR = style.size * 2.0
        let glowRect = CGRect(x: screen.x - glowR, y: screen.y - glowR,
                              width: glowR * 2, height: glowR * 2)
        gc.fill(Path(ellipseIn: glowRect),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: style.color.opacity(0.35), location: 0.0),
                        .init(color: style.color.opacity(0.0), location: 1.0),
                    ]),
                    center: screen,
                    startRadius: 0,
                    endRadius: glowR
                ))

        // Filled core
        let core = style.size
        let coreRect = CGRect(x: screen.x - core, y: screen.y - core,
                              width: core * 2, height: core * 2)
        gc.fill(Path(ellipseIn: coreRect), with: .color(inner))

        // White inner highlight (1pt) for the next/live marker
        if marker.tier == .next || marker.tier == .live {
            let hi: CGFloat = 1.4
            let hiRect = CGRect(x: screen.x - hi, y: screen.y - hi,
                                width: hi * 2, height: hi * 2)
            gc.fill(Path(ellipseIn: hiRect),
                    with: .color(.white.opacity(0.95)))
        }
    }

    private func paintSelectionRing(into gc: inout GraphicsContext,
                                    center: CGPoint, radius: CGFloat) {
        guard let id = selectedRaceId,
              let marker = markers.first(where: { $0.id == id }) else { return }
        let v = SphericalProjection.unitVector(
            latitudeDegrees: marker.latitude,
            longitudeDegrees: marker.longitude
        )
        let r = SphericalProjection.rotate(v, yaw: viewport.yaw, pitch: viewport.pitch)
        guard r.z > 0 else { return }
        let screen = SphericalProjection.project(rotated: r, center: center, radius: Double(radius))
        let ringR: CGFloat = 11
        let ringRect = CGRect(x: screen.x - ringR, y: screen.y - ringR,
                              width: ringR * 2, height: ringR * 2)
        gc.stroke(Path(ellipseIn: ringRect),
                  with: .color(PTColor.primaryStrong),
                  lineWidth: 2.0)
    }

    // MARK: - Gestures

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                if !isDragging {
                    isDragging = true
                    dragStartYaw = viewport.yaw
                    dragStartPitch = viewport.pitch
                }
                viewport.yaw = dragStartYaw - value.translation.width * 0.0087
                viewport.pitch = dragStartPitch - value.translation.height * 0.0087
            }
            .onEnded { _ in
                isDragging = false
                // Phase 6A.14 — Snap selection to the marker closest to the
                // front-centre of the globe so the strip auto-scrolls and the
                // bottom card reflects what the user just framed.
                snapSelectionToFrontCenter(
                    canvasSize: CGSize(width: diameter, height: diameter)
                )
            }
    }

    /// Phase 6F #11 — Pinch to zoom 1.0× → 2.5×. Composes with the drag
    /// gesture via `.simultaneously` so the user can rotate AND zoom at
    /// the same time without one stealing the touch.
    private var zoomGesture: some Gesture {
        MagnificationGesture(minimumScaleDelta: 0.01)
            .onChanged { scale in
                // Treat each gesture as relative — start from current zoom.
                if !isPinching {
                    isPinching = true
                    pinchStartZoom = viewport.zoom
                }
                viewport.zoom = pinchStartZoom * Double(scale)
            }
            .onEnded { _ in
                isPinching = false
            }
    }

    /// Phase 6A.14 — Find the visible marker whose projection is closest to
    /// the canvas centre and update `selectedRaceId` if it differs from the
    /// current one. Bail out if no marker is reasonably close (so a wild
    /// drag into open ocean doesn't suddenly switch selection).
    private func snapSelectionToFrontCenter(canvasSize: CGSize) {
        let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
        let radius = Double(min(canvasSize.width, canvasSize.height) / 2 - 2)
        var bestId: String?
        var bestDistance: CGFloat = .infinity
        for marker in markers {
            let v = SphericalProjection.unitVector(
                latitudeDegrees: marker.latitude, longitudeDegrees: marker.longitude
            )
            let r = SphericalProjection.rotate(v, yaw: viewport.yaw, pitch: viewport.pitch)
            if r.z <= 0 { continue }
            let screen = SphericalProjection.project(rotated: r, center: center, radius: radius)
            let dx = screen.x - center.x
            let dy = screen.y - center.y
            let d = sqrt(dx * dx + dy * dy)
            if d < bestDistance {
                bestDistance = d
                bestId = marker.id
            }
        }
        // 0.55 × radius ≈ comfortable "this marker is near the centre" gate.
        let threshold = CGFloat(radius) * 0.55
        guard let bestId, bestDistance < threshold else { return }
        if bestId != selectedRaceId {
            withAnimation(Motion.spring) {
                selectedRaceId = bestId
            }
        }
    }

    private func handleTap(at point: CGPoint, canvasSize: CGSize) {
        let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
        let radius = Double(min(canvasSize.width, canvasSize.height) / 2 - 2)
        // Find the closest visible marker within hit slop.
        let hitSlop: CGFloat = 22
        var bestId: String?
        var bestDistance: CGFloat = .infinity
        for marker in markers {
            let v = SphericalProjection.unitVector(
                latitudeDegrees: marker.latitude, longitudeDegrees: marker.longitude
            )
            let r = SphericalProjection.rotate(v, yaw: viewport.yaw, pitch: viewport.pitch)
            if r.z <= 0 { continue }
            let screen = SphericalProjection.project(rotated: r, center: center, radius: radius)
            let dx = screen.x - point.x
            let dy = screen.y - point.y
            let d = sqrt(dx * dx + dy * dy)
            if d < hitSlop && d < bestDistance {
                bestDistance = d
                bestId = marker.id
            }
        }
        guard let bestId else { return }
        // Phase 6B — Mini-globe: one tap selects + navigates.
        if singleTapNavigate {
            withAnimation(Motion.spring) { selectedRaceId = bestId }
            if let onNavigate {
                onNavigate(bestId)
            } else {
                openDestination(.race(bestId))
            }
            return
        }
        // Phase 6A.15 — Full-globe: tap-on-already-selected = open RaceDetail.
        // First tap selects (and the card flies in below), second tap
        // navigates. Mirrors iOS Maps: tap pin selects, tap pin info opens.
        if bestId == selectedRaceId {
            if let onNavigate {
                onNavigate(bestId)
            } else {
                openDestination(.race(bestId))
            }
            return
        }
        withAnimation(Motion.spring) {
            selectedRaceId = bestId
        }
    }

    // MARK: - Adaptive colours

    private var sphereCenterColor: Color {
        colorScheme == .dark
            ? Color(hex: 0x111524).opacity(0.95)
            : Color.white.opacity(0.65)
    }
    private var sphereEdgeColor: Color {
        colorScheme == .dark
            ? Color(hex: 0x05070C).opacity(0.95)
            : PTColor.primarySoft.opacity(0.32)
    }
    private var haloInnerAlpha: Double {
        colorScheme == .dark ? 0.18 : 0.10
    }
    private var landDotColor: Color {
        // Phase 6D #2 — Bumped light-mode opacity 0.55 → 0.72 so the dots
        // read as solid continents rather than dust against the white
        // glass backdrop. Dark mode unchanged (already crisp).
        colorScheme == .dark ? Color.white.opacity(0.85) : PTColor.primary.opacity(0.72)
    }

    // MARK: - Accessibility

    private var selectedAccessibilityValue: String {
        if let id = selectedRaceId,
           let marker = markers.first(where: { $0.id == id }) {
            return "选中 \(marker.roundLabel) \(marker.grandPrixNameZh),\(marker.locationDisplay)"
        }
        return "共 \(markers.count) 站赛事。双击切换至列表查看详情。"
    }
}

/// Visual style per marker tier.
struct MarkerStyle {
    let color: Color
    let size: CGFloat

    static func style(for tier: GlobeRaceMarker.Tier) -> MarkerStyle {
        switch tier {
        case .live:           return .init(color: PTColor.live,          size: 5.5)
        case .next:           return .init(color: PTColor.primary,       size: 5.0)
        case .upcomingLater:  return .init(color: PTColor.amber,         size: 3.5)
        case .done:           return .init(color: PTColor.textTertiary,  size: 2.8)
        }
    }

    /// Phase 6A.17 — Marker-aware style. For `.done` races with a known
    /// winner team livery, swaps the grey base for the team's canonical
    /// colour and bumps the size up a notch so the dot reads as a
    /// "memory" of who won there, not just a faded ghost.
    static func style(for marker: GlobeRaceMarker) -> MarkerStyle {
        if marker.tier == .done,
           let hex = marker.winnerTeamColorHex,
           let color = Color(hexString: hex) {
            return .init(color: color, size: 3.4)
        }
        return style(for: marker.tier)
    }
}
