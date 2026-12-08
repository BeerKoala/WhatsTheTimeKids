//
//  AnalogClockView.swift
//  WhatsTheTimeKids
//
//  Created by Alex Dess.
//  Modified by Beer_Koala.
//

import SwiftUI
import UIKit

/// A scalable teaching clock. The face is drawn entirely with SwiftUI so it remains
/// crisp at every device size and supports all Dynamic Type settings.
public struct AnalogClockView: View {
    public let time: ClockTime
    public let theme: HeroTheme
    public let language: LearningLanguage
    public let showsMinuteTicks: Bool

    public init(
        time: ClockTime,
        theme: HeroTheme = .skyGuardian,
        language: LearningLanguage = .german,
        showsMinuteTicks: Bool = true
    ) {
        self.time = time
        self.theme = theme
        self.language = language
        self.showsMinuteTicks = showsMinuteTicks
    }

    public var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let center = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)
            let radius = side * 0.46
            let palette = theme.palette

            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [.white, palette.background],
                            center: .center,
                            startRadius: 0,
                            endRadius: radius
                        )
                    )
                    .frame(width: side * 0.96, height: side * 0.96)
                    .shadow(color: palette.ink.opacity(0.14), radius: side * 0.035, y: side * 0.02)

                Circle()
                    .stroke(palette.primary, lineWidth: max(side * 0.025, 4))
                    .frame(width: side * 0.92, height: side * 0.92)

                if showsMinuteTicks {
                    minuteTicks(side: side, radius: radius, color: palette.ink)
                }

                hourNumbers(center: center, radius: radius, color: palette.ink, side: side)

                ClockHandShape(
                    degrees: time.hourHandDegrees,
                    length: radius * 0.50
                )
                .stroke(
                    palette.ink,
                    style: StrokeStyle(lineWidth: max(side * 0.034, 7), lineCap: .round)
                )

                ClockHandShape(
                    degrees: time.minuteHandDegrees,
                    length: radius * 0.72
                )
                .stroke(
                    palette.primary,
                    style: StrokeStyle(lineWidth: max(side * 0.022, 5), lineCap: .round)
                )

                Circle()
                    .fill(palette.secondary)
                    .overlay(Circle().stroke(.white, lineWidth: 2))
                    .frame(width: side * 0.075, height: side * 0.075)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(LearningCopy.text(.questionPrompt, language: language))
        .accessibilityValue(teachingDescription)
    }

    private var teachingDescription: String {
        let hour = time.hour == 0 ? 12 : time.hour
        let minuteNumber = time.minute == 0 ? 12 : time.minute / 5
        let nextHour = hour == 12 ? 1 : hour + 1

        return switch (language, time.minute) {
        case (.german, 0):
            "Der lange Zeiger zeigt auf 12. Der kurze Zeiger zeigt auf \(hour)."
        case (.english, 0):
            "The long hand points to 12. The short hand points to \(hour)."
        case (.russian, 0):
            "Длинная стрелка показывает на 12. Короткая стрелка показывает на \(hour)."
        case (.german, _):
            "Der lange Zeiger zeigt auf \(minuteNumber). Der kurze Zeiger steht zwischen \(hour) und \(nextHour)."
        case (.english, _):
            "The long hand points to \(minuteNumber). The short hand is between \(hour) and \(nextHour)."
        case (.russian, _):
            "Длинная стрелка показывает на \(minuteNumber). Короткая стрелка стоит между \(hour) и \(nextHour)."
        }
    }

    @ViewBuilder
    private func minuteTicks(side: CGFloat, radius: CGFloat, color: Color) -> some View {
        ForEach(0..<60, id: \.self) { minute in
            let isHour = minute.isMultiple(of: 5)
            Capsule()
                .fill(color.opacity(isHour ? 0.78 : 0.30))
                .frame(
                    width: isHour ? max(side * 0.014, 3) : max(side * 0.006, 1.5),
                    height: side * (isHour ? Layout.hourTickLength : Layout.minuteTickLength)
                )
                .offset(y: -radius * Layout.tickCenter)
                .rotationEffect(.degrees(Double(minute) * 6))
        }
    }

    /// Shared proportions, so the numbers keep their distance from the ticks.
    private enum Layout {
        /// Distance of the tick centres from the middle, as a share of the radius.
        static let tickCenter: CGFloat = 0.91
        /// Tick lengths as a share of the clock's size.
        static let hourTickLength: CGFloat = 0.055
        static let minuteTickLength: CGFloat = 0.025
        /// Number size and the gap between a number and the hour tick's inner end.
        static let numberSize: CGFloat = 0.088
        static let numberGap: CGFloat = 0.011
    }

    /// Each number is placed by its own size: its box may come no closer to the
    /// inner end of the hour ticks than `numberGap`. Narrow numbers on the axes
    /// (12, 3, 6, 9) stay where they always were; wide ones on the diagonals,
    /// such as 10 and 11, move in just enough not to touch the ticks.
    @ViewBuilder
    private func hourNumbers(center: CGPoint, radius: CGFloat, color: Color, side: CGFloat) -> some View {
        let fontSize = side * Layout.numberSize
        let font = Self.numberFont(size: fontSize)
        let tickInnerEnd = radius * Layout.tickCenter - side * Layout.hourTickLength / 2
        let limit = tickInnerEnd - side * Layout.numberGap

        ForEach(1...12, id: \.self) { hour in
            let angle = Double(hour) * .pi / 6 - .pi / 2
            let direction = CGPoint(x: CGFloat(cos(angle)), y: CGFloat(sin(angle)))
            let size = Self.numberSize("\(hour)", font: font)
            // How far the number's box reaches out along its direction from its centre.
            let reach = size.width / 2 * abs(direction.x) + size.height / 2 * abs(direction.y)
            let distance = limit - reach

            Text("\(hour)")
                .font(.system(size: fontSize, weight: .heavy, design: .rounded))
                .foregroundStyle(color)
                .position(
                    x: center.x + direction.x * distance,
                    y: center.y + direction.y * distance
                )
        }
    }

    /// The UIKit twin of the SwiftUI font used for the numbers, for measuring them.
    private static func numberFont(size: CGFloat) -> UIFont {
        let system = UIFont.systemFont(ofSize: size, weight: .heavy)
        guard let rounded = system.fontDescriptor.withDesign(.rounded) else { return system }
        return UIFont(descriptor: rounded, size: size)
    }

    /// Visible size of a number: its advance width and the height of the digits,
    /// which is the font's cap height for lining figures.
    private static func numberSize(_ text: String, font: UIFont) -> CGSize {
        let width = (text as NSString).size(withAttributes: [.font: font]).width
        return CGSize(width: width, height: font.capHeight)
    }
}

private struct ClockHandShape: Shape {
    let degrees: Double
    let length: CGFloat

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radians = degrees * .pi / 180 - .pi / 2
        let endpoint = CGPoint(
            x: center.x + CGFloat(cos(radians)) * length,
            y: center.y + CGFloat(sin(radians)) * length
        )

        var path = Path()
        path.move(to: center)
        path.addLine(to: endpoint)
        return path
    }
}
