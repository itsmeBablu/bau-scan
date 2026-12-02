import SwiftUI

/// Native rendering of dwalkscan-loading-transparent.svg. No web view or scripts.
struct DWalkLoadingView:View {
    var title:LocalizedStringKey = "Working…"
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var started = Date()
    @State private var visible = false
    var body:some View {
        VStack(spacing:DS.Spacing.s) {
            TimelineView(.animation(minimumInterval:1.0/30,paused:reduceMotion || !visible)) { timeline in
                let phase = timeline.date.timeIntervalSince(started).truncatingRemainder(dividingBy:3.1)
                let draw = reduceMotion || phase >= 1.4 ? 1 : smooth(phase/1.4)
                let erase = reduceMotion || phase < 1.9 ? 0 : smooth(min(1,(phase-1.9)/0.9))
                GeometryReader { geo in
                    let scale = geo.size.width/512
                    ZStack {
                        Path { p in
                            p.move(to:CGPoint(x:256*scale,y:163.75*scale))
                            for point in [(375.0,253.0),(375.0,512.0),(137.0,512.0),(137.0,253.0)] { p.addLine(to:CGPoint(x:point.0*scale,y:point.1*scale)) }; p.closeSubpath()
                        }.fill(Color(red:1,green:247.0/255,blue:214.0/255))
                        band([(44,512),(44,207),(256,48),(468,207),(468,512)],scale:scale)
                            .trim(from:CGFloat(erase),to:CGFloat(max(erase,draw))).stroke(Color(red:251.0/255,green:191.0/255,blue:36.0/255),style:StrokeStyle(lineWidth:54*scale,lineCap:.butt,lineJoin:.miter))
                        band([(408,512),(408,237),(256,123),(104,237),(104,512)],scale:scale)
                            .trim(from:CGFloat(erase),to:CGFloat(max(erase,draw))).stroke(Color(red:253.0/255,green:230.0/255,blue:138.0/255),style:StrokeStyle(lineWidth:54*scale,lineCap:.butt,lineJoin:.miter))
                    }
                }.frame(width:64,height:64).accessibilityHidden(true)
            }
            Text(title).font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth:.infinity,maxHeight:.infinity).opacity(visible ? 1 : 0)
            .accessibilityElement(children:.combine).accessibilityHidden(!visible).allowsHitTesting(false)
            .task {
                do { try await Task.sleep(for:.milliseconds(300)) } catch { return }
                guard !Task.isCancelled else { return }; started = Date(); visible = true
            }
    }
    private func smooth(_ value:Double) -> Double { value*value*(3-2*value) }
    private func band(_ points:[(Double,Double)],scale:CGFloat) -> Path {
        Path { p in for (index,point) in points.enumerated() {
            let point = CGPoint(x:point.0*scale,y:point.1*scale)
            if index == 0 { p.move(to:point) } else { p.addLine(to:point) }
        } }
    }
}

/// Only while the first catalogue actually loads; no artificial splash delay.
struct DWalkStartupView:View {
    var body:some View {
        ZStack {
            DS.ColorToken.surface.color.ignoresSafeArea()
            Image("BrandMark").resizable().scaledToFit().frame(width:144,height:144).accessibilityHidden(true)
            VStack { Spacer(); Text(verbatim:"dWalkScan").font(.title3.weight(.semibold)).padding(.bottom,DS.Spacing.xl) }
        }.accessibilityLabel(Text(verbatim:"dWalkScan"))
    }
}
