import Foundation

func timeAgoText(from date: Date, relativeTo now: Date = Date()) -> String {
    let calendar = Calendar.current
    let components = calendar.dateComponents([.minute, .hour, .day], from: date, to: now)
    
    guard let days = components.day, let hours = components.hour, let minutes = components.minute else {
        return String(localized: "vor einiger Zeit")
    }

    // The components add up to the interval, so check the largest unit first:
    // after 2 h 5 min, `minutes` is 5.
    if days > 0 {
        let dayText = days == 1 ? String(localized: "Tag") : String(localized: "Tagen")
        return String(localized: "vor \(days) \(dayText)")
    } else if hours > 0 {
        let hourText = hours == 1 ? String(localized: "Stunde") : String(localized: "Stunden")
        return String(localized: "vor \(hours) \(hourText)")
    } else if minutes > 0 {
        let minuteText = minutes == 1 ? String(localized: "Minute") : String(localized: "Minuten")
        return String(localized: "vor \(minutes) \(minuteText)")
    } else {
        return String(localized: "gerade jetzt")
    }
}
