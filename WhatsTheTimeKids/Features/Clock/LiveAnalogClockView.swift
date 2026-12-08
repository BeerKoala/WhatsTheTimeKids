//
//  LiveAnalogClockView.swift
//  WhatsTheTimeKids
//
//  Created by Alex Dess.
//

import SwiftUI

/// A real-time companion clock. Lessons use fixed `ClockTime` values, while this view
/// can be shown on a home or free-play screen to connect learning to the current time.
public struct LiveAnalogClockView: View {
    public let theme: HeroTheme
    public let language: LearningLanguage
    public let uses24HourClock: Bool

    public init(
        theme: HeroTheme = .skyGuardian,
        language: LearningLanguage = .german,
        uses24HourClock: Bool = false
    ) {
        self.theme = theme
        self.language = language
        self.uses24HourClock = uses24HourClock
    }

    public var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let components = Calendar.autoupdatingCurrent.dateComponents(
                [.hour, .minute],
                from: context.date
            )
            let hour = components.hour ?? 12
            let minute = components.minute ?? 0
            let time = uses24HourClock
                ? ClockTime(dayHour: hour, minute: minute)
                : ClockTime(hour: hour, minute: minute)

            VStack(spacing: WhatsTheTimeKidsSpacing.small) {
                AnalogClockView(time: time, theme: theme, language: language)
                Text(time.digitalText(language: language, includesSuffix: language == .german))
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .foregroundStyle(theme.palette.ink)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(LearningCopy.text(.liveClock, language: language))
        }
    }
}
