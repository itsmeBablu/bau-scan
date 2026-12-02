import SwiftUI

/// Native rendering of dwalkscan-loading-transparent.svg (faceted 3D style). No web view or scripts.
struct DWalkLoadingView:View {
    var title:LocalizedStringKey = "Working…"
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var started = Date()
    @State private var visible = false

    private var backGradient:LinearGradient {
        LinearGradient(
            stops:[
                .init(color:Color(red:253.0/255,green:224.0/255,blue:71.0/255),location:0),
                .init(color:Color(red:251.0/255,green:191.0/255,blue:36.0/255),location:0.497),
                .init(color:Color(red:229.0/255,green:142.0/255,blue:9.0/255),location:0.503),
                .init(color:Color(red:194.0/255,green:102.0/255,blue:4.0/255),location:1)
            ],
            startPoint:.leading,
            endPoint:.trailing
        )
    }

    private var middleGradient:LinearGradient {
        LinearGradient(
            stops:[
                .init(color:Color(red:254.0/255,green:252.0/255,blue:232.0/255),location:0),
                .init(color:Color(red:253.0/255,green:224.0/255,blue:71.0/255),location:0.497),
                .init(color:Color(red:252.0/255,green:211.0/255,blue:77.0/255),location:0.503),
                .init(color:Color(red:245.0/255,green:158.0/255,blue:11.0/255),location:1)
            ],
            startPoint:.leading,
            endPoint:.trailing
        )
    }

    private var shadowColor:Color {
        colorScheme == .dark
            ? Color.black.opacity(0.45)
            : Color(red:69.0/255,green:26.0/255,blue:3.0/255).opacity(0.24)
    }

    var body:some View {
        VStack(spacing:DS.Spacing.s) {
            TimelineView(.animation(minimumInterval:1.0/30,paused:reduceMotion || !visible)) { timeline in
                let phase = timeline.date.timeIntervalSince(started).truncatingRemainder(dividingBy:3.1)
                let draw = reduceMotion || phase >= 1.4 ? 1 : smooth(phase/1.4)
                let erase = reduceMotion || phase < 1.9 ? 0 : smooth(min(1,(phase-1.9)/0.9))
                GeometryReader { geo in
                    let scale = geo.size.width/512
                    ZStack {
                        ZStack {
                            polygon([(256.0,163.75),(256.0,512.0),(137.0,512.0),(137.0,253.0)],scale:scale)
                                .fill(LinearGradient(
                                    colors:[Color.white,Color(red:1,green:251.0/255,blue:235.0/255),Color(red:254.0/255,green:243.0/255,blue:199.0/255)],
                                    startPoint:.topLeading,endPoint:.bottomTrailing))
                            polygon([(256.0,163.75),(375.0,253.0),(375.0,512.0),(256.0,512.0)],scale:scale)
                                .fill(LinearGradient(
                                    colors:[Color(red:254.0/255,green:249.0/255,blue:195.0/255),Color(red:254.0/255,green:240.0/255,blue:168.0/255),Color(red:253.0/255,green:224.0/255,blue:122.0/255)],
                                    startPoint:.topLeading,endPoint:.bottomTrailing))
                            band([(138.5,254.0),(256.0,165.5)],scale:scale)
                                .stroke(Color.white.opacity(0.88),lineWidth:max(0.75,2*scale))
                        }.shadow(color:shadowColor,radius:max(1.5,3*scale),x:scale,y:2.5*scale)

                        Rectangle().fill(backGradient)
                            .mask {
                                band([(44,512),(44,207),(256,48),(468,207),(468,512)],scale:scale)
                                    .trim(from:CGFloat(erase),to:CGFloat(max(erase,draw)))
                                    .stroke(style:StrokeStyle(lineWidth:54*scale,lineCap:.butt,lineJoin:.miter))
                            }
                            .shadow(color:shadowColor,radius:max(1.5,3*scale),x:scale,y:2.5*scale)

                        Rectangle().fill(middleGradient)
                            .mask {
                                band([(408,512),(408,237),(256,123),(104,237),(104,512)],scale:scale)
                                    .trim(from:CGFloat(erase),to:CGFloat(max(erase,draw)))
                                    .stroke(style:StrokeStyle(lineWidth:54*scale,lineCap:.butt,lineJoin:.miter))
                            }
                            .shadow(color:shadowColor,radius:max(1.5,3*scale),x:scale,y:2.5*scale)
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
    private func polygon(_ points:[(Double,Double)],scale:CGFloat) -> Path {
        Path { p in
            for (index,point) in points.enumerated() {
                let point = CGPoint(x:point.0*scale,y:point.1*scale)
                if index == 0 { p.move(to:point) } else { p.addLine(to:point) }
            }
            p.closeSubpath()
        }
    }
}

/// Only while the first catalogue actually loads; no artificial splash delay.
struct DWalkStartupView:View {
    var body:some View {
        ZStack {
            DS.ColorToken.surface.color.ignoresSafeArea()
            VStack(spacing:DS.Spacing.m) {
                Image("BrandMark").resizable().scaledToFit().frame(width:144,height:144).accessibilityHidden(true)
                Text(verbatim:"dWalkScan").font(.title2.weight(.semibold))
            }
        }.accessibilityLabel(Text(verbatim:"dWalkScan"))
    }
}
