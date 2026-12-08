//
//  SettableClockView.swift
//  WhatsTheTimeKids
//
//  Created by Beer_Koala on 07.12.2026.
//

import SwiftUI
import UIKit

/// The teaching clock with hands a child can drag. Like a real clock, both hands
/// are driven by one time: dragging the minute hand carries the hour hand along,
/// and dragging the hour hand spins the minute hand twelve times as fast.
public struct SettableClockView: View {
    @Binding private var time: ClockTime
    private let theme: HeroTheme
    private let language: LearningLanguage
    /// Snapping step in minutes: 1 for free play, the level's step in exercises.
    private let stepMinutes: Int

    @State private var draggedHand: Hand?
    /// A touch that started away from both hands does nothing until it ends.
    @State private var isIgnoringDrag = false
    @State private var lastFingerDegrees: Double?
    /// Unsnapped minutes while dragging, so slow movements still add up.
    @State private var dragMinutes: Double = 0

    private enum Hand { case hour, minute }

    public init(
        time: Binding<ClockTime>,
        theme: HeroTheme = .skyGuardian,
        language: LearningLanguage = .german,
        stepMinutes: Int = 1
    ) {
        _time = time
        self.theme = theme
        self.language = language
        self.stepMinutes = max(1, stepMinutes)
    }

    public var body: some View {
        AnalogClockView(time: time, theme: theme, language: language)
            .overlay {
                GeometryReader { geometry in
                    Circle()
                        .fill(Color.clear)
                        .contentShape(Circle())
                        .gesture(dragGesture(in: geometry.size))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(LearningCopy.text(.setClockHands, language: language))
            .accessibilityValue(time.spokenText(language: language))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: setMinutes(minutesOfTime + Double(stepMinutes))
                case .decrement: setMinutes(minutesOfTime - Double(stepMinutes))
                @unknown default: break
                }
            }
            .accessibilityIdentifier("settable-clock")
    }

    private func dragGesture(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard !isIgnoringDrag else { return }
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let finger = Self.degrees(of: value.location, around: center)
                guard let previous = lastFingerDegrees, let grabbed = draggedHand else {
                    // First touch: it must land on a hand, otherwise the drag is ignored.
                    guard let hand = self.grabbedHand(
                        at: value.startLocation,
                        center: center,
                        radius: min(size.width, size.height) * 0.46
                    ) else {
                        isIgnoringDrag = true
                        return
                    }
                    draggedHand = hand
                    lastFingerDegrees = finger
                    dragMinutes = minutesOfTime
                    return
                }
                // The shortest way round, so crossing 12 does not jump a whole turn.
                var delta = finger - previous
                if delta > 180 { delta -= 360 }
                if delta < -180 { delta += 360 }
                lastFingerDegrees = finger
                // Minute hand: 6° per minute. Hour hand: 30° per hour, so 0.5° per minute.
                dragMinutes += grabbed == .minute ? delta / 6 : delta * 2
                setMinutes(dragMinutes)
            }
            .onEnded { _ in
                draggedHand = nil
                lastFingerDegrees = nil
                isIgnoringDrag = false
            }
    }

    /// The hand under the finger, or `nil` when the touch misses both. A hand
    /// counts as touched within a finger's width of its line, from the centre to
    /// its tip. Where the hands overlap, the short hour hand wins near the centre.
    private func grabbedHand(at point: CGPoint, center: CGPoint, radius: CGFloat) -> Hand? {
        // Lengths match `AnalogClockView`; a finger is about 44 pt wide.
        let hourLength = radius * 0.50
        let minuteLength = radius * 0.72
        let tolerance = max(22, radius * 0.12)

        let toHour = Self.distance(from: point, toHandAt: time.hourHandDegrees,
                                   length: hourLength, center: center)
        let toMinute = Self.distance(from: point, toHandAt: time.minuteHandDegrees,
                                     length: minuteLength, center: center)
        let touchesHour = toHour <= tolerance
        let touchesMinute = toMinute <= tolerance

        switch (touchesHour, touchesMinute) {
        case (true, true):
            let fromCenter = hypot(point.x - center.x, point.y - center.y)
            return fromCenter <= hourLength ? .hour : .minute
        case (true, false): return .hour
        case (false, true): return .minute
        case (false, false): return nil
        }
    }

    /// Distance from a point to a hand drawn from the centre at `degrees`.
    private static func distance(
        from point: CGPoint,
        toHandAt degrees: Double,
        length: CGFloat,
        center: CGPoint
    ) -> CGFloat {
        let radians = degrees * .pi / 180
        let tip = CGPoint(x: center.x + CGFloat(sin(radians)) * length,
                          y: center.y - CGFloat(cos(radians)) * length)
        let hand = CGPoint(x: tip.x - center.x, y: tip.y - center.y)
        let finger = CGPoint(x: point.x - center.x, y: point.y - center.y)
        let lengthSquared = hand.x * hand.x + hand.y * hand.y
        // Position along the hand, clamped to the segment between centre and tip.
        let along = lengthSquared > 0
            ? min(max((finger.x * hand.x + finger.y * hand.y) / lengthSquared, 0), 1)
            : 0
        let closest = CGPoint(x: hand.x * along, y: hand.y * along)
        return hypot(finger.x - closest.x, finger.y - closest.y)
    }

    /// Minutes since 0:00 (or 12:00 on a twelve-hour clock).
    private var minutesOfTime: Double {
        Double((time.dayHour ?? time.hour % 12) * 60 + time.minute)
    }

    private func setMinutes(_ minutes: Double) {
        let step = Double(stepMinutes)
        let snapped = Int((minutes / step).rounded() * step)
        let newTime = time.dayHour == nil
            ? ClockTime(hour: 0, minute: snapped)
            : ClockTime(dayHour: 0, minute: snapped)
        guard newTime != time else { return }
        // A light tick on every five-minute mark, like a dial clicking into place.
        if snapped % 5 == 0 || stepMinutes >= 5 {
            UISelectionFeedbackGenerator().selectionChanged()
        }
        time = newTime
    }

    /// 0° at 12 o'clock, growing clockwise, like `ClockTime`'s hand angles.
    private static func degrees(of point: CGPoint, around center: CGPoint) -> Double {
        let radians = atan2(Double(point.x - center.x), Double(center.y - point.y))
        let degrees = radians * 180 / .pi
        return degrees < 0 ? degrees + 360 : degrees
    }
}

/// Free play: only the clock, with hands the child can turn, and the minutes
/// (0, 5, 10 … 55) written small around the outside of the face.
struct FreestyleClockView: View {
    @Binding var time: ClockTime
    let theme: HeroTheme
    let language: LearningLanguage

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            ZStack {
                MinuteLabelsRing(side: side, color: theme.palette.ink)
                // The face is a little smaller so the minute labels fit around it.
                SettableClockView(time: $time, theme: theme, language: language)
                    .frame(width: side * 0.84, height: side * 0.84)
            }
            .frame(width: side, height: side)
            .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
        }
        .padding(16)
        .frame(maxWidth: 600, maxHeight: .infinity)
        .frame(maxWidth: .infinity)
    }
}

/// Small minute numbers outside the dial, each opposite its five-minute mark.
private struct MinuteLabelsRing: View {
    let side: CGFloat
    let color: Color

    var body: some View {
        // The face's outer ring is at 0.46 of the clock's size (0.84 of `side`),
        // so labels at 0.46 of `side` sit just outside it.
        let radius = side * 0.46
        ZStack {
            ForEach(0..<12, id: \.self) { index in
                let radians = Double(index) * .pi / 6
                Text("\(index * 5)")
                    .font(.system(size: max(side * 0.042, 11), weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(color.opacity(0.62))
                    .position(
                        x: side / 2 + CGFloat(sin(radians)) * radius,
                        y: side / 2 - CGFloat(cos(radians)) * radius
                    )
            }
        }
        .frame(width: side, height: side)
        // The clock itself already reads the time for VoiceOver.
        .accessibilityHidden(true)
    }
}

extension ClockTime {
    /// The device's current time on the twelve-hour dial.
    static func now(calendar: Calendar = .autoupdatingCurrent) -> ClockTime {
        let components = calendar.dateComponents([.hour, .minute], from: Date())
        return ClockTime(hour: components.hour ?? 12, minute: components.minute ?? 0)
    }
}
