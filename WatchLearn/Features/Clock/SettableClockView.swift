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
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let finger = Self.degrees(of: value.location, around: center)
                guard let previous = lastFingerDegrees, let grabbed = draggedHand else {
                    // First touch: pick the hand and remember where the finger is.
                    draggedHand = self.grabbedHand(
                        at: value.location,
                        center: center,
                        radius: min(size.width, size.height) * 0.46
                    )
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
            }
    }

    /// Grabs the hand the finger is closest to; near the centre the short hour
    /// hand wins, further out the long minute hand.
    private func grabbedHand(at point: CGPoint, center: CGPoint, radius: CGFloat) -> Hand {
        let finger = Self.degrees(of: point, around: center)
        let distance = hypot(point.x - center.x, point.y - center.y) / max(radius, 1)
        let toHour = Self.angularDistance(finger, time.hourHandDegrees)
        let toMinute = Self.angularDistance(finger, time.minuteHandDegrees)
        let nearHour = toHour < 35
        let nearMinute = toMinute < 35
        if nearHour && nearMinute { return distance < 0.6 ? .hour : .minute }
        if nearHour { return .hour }
        if nearMinute { return .minute }
        return distance < 0.6 ? .hour : .minute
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

    private static func angularDistance(_ first: Double, _ second: Double) -> Double {
        let difference = abs(first - second).truncatingRemainder(dividingBy: 360)
        return min(difference, 360 - difference)
    }
}

/// Free play: only the clock, with hands the child can turn.
struct FreestyleClockView: View {
    @Binding var time: ClockTime
    let theme: HeroTheme
    let language: LearningLanguage

    var body: some View {
        SettableClockView(time: $time, theme: theme, language: language)
            .padding(24)
            .frame(maxWidth: 560, maxHeight: .infinity)
            .frame(maxWidth: .infinity)
    }
}

extension ClockTime {
    /// The device's current time on the twelve-hour dial.
    static func now(calendar: Calendar = .autoupdatingCurrent) -> ClockTime {
        let components = calendar.dateComponents([.hour, .minute], from: Date())
        return ClockTime(hour: components.hour ?? 12, minute: components.minute ?? 0)
    }
}
