import Foundation

extension Locale {
    /// L'interfaccia di Pocket è in italiano: importi e date usano sempre il formato italiano.
    static let pocket = Locale(identifier: "it_IT")
}

extension Calendar {
    /// Calendario usato per tutti i calcoli mensili (settimana che inizia di lunedì,
    /// fuso orario del dispositivo).
    static let pocket: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = .pocket
        calendar.timeZone = .autoupdatingCurrent
        calendar.firstWeekday = 2
        return calendar
    }()
}

extension String {
    /// "novembre 2026" → "Novembre 2026".
    var capitalizedFirstLetter: String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }

    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

extension Date {
    /// "30 nov"
    var pocketShortDay: String {
        formatted(.dateTime.day().month(.abbreviated).locale(.pocket))
    }

    /// "Lunedì 30 novembre" (con l'anno se diverso da quello corrente).
    var pocketDayHeader: String {
        let sameYear = Calendar.pocket.isDate(self, equalTo: Date(), toGranularity: .year)
        let style: Date.FormatStyle = sameYear
            ? .dateTime.weekday(.wide).day().month(.wide).locale(.pocket)
            : .dateTime.weekday(.wide).day().month(.wide).year().locale(.pocket)
        return formatted(style).capitalizedFirstLetter
    }

    /// "30 novembre 2026"
    var pocketLongDate: String {
        formatted(.dateTime.day().month(.wide).year().locale(.pocket))
    }

    /// "30 novembre 2026 alle 14:05"
    var pocketDateTime: String {
        formatted(.dateTime.day().month(.wide).year().hour().minute().locale(.pocket))
    }
}
