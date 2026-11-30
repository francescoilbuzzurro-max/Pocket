import Foundation

/// Raccolta di icone SF Symbols disponibili per categorie e conti.
enum IconCatalog {
    struct Section: Identifiable {
        let title: String
        let symbols: [String]
        var id: String { title }
    }

    static let sections: [Section] = [
        Section(title: "Denaro", symbols: [
            "creditcard.fill", "banknote.fill", "building.columns.fill", "wallet.pass.fill",
            "eurosign.circle.fill", "dollarsign.circle.fill", "chart.line.uptrend.xyaxis",
            "chart.pie.fill", "percent", "briefcase.fill", "giftcard.fill", "tag.fill",
        ]),
        Section(title: "Cibo", symbols: [
            "fork.knife", "cup.and.saucer.fill", "takeoutbag.and.cup.and.straw.fill",
            "wineglass.fill", "mug.fill", "birthday.cake.fill", "carrot.fill", "cart.fill",
        ]),
        Section(title: "Trasporti e viaggi", symbols: [
            "car.fill", "bus.fill", "tram.fill", "bicycle", "scooter", "fuelpump.fill",
            "airplane", "ferry.fill", "suitcase.fill", "beach.umbrella.fill", "map.fill",
            "globe.europe.africa.fill", "tent.fill", "bed.double.fill",
        ]),
        Section(title: "Casa", symbols: [
            "house.fill", "lightbulb.fill", "bolt.fill", "drop.fill", "flame.fill", "wifi",
            "sofa.fill", "hammer.fill", "wrench.and.screwdriver.fill", "key.fill", "leaf.fill",
        ]),
        Section(title: "Shopping", symbols: [
            "bag.fill", "basket.fill", "tshirt.fill", "gift.fill", "eyeglasses", "scissors",
            "handbag.fill", "shippingbox.fill",
        ]),
        Section(title: "Svago", symbols: [
            "gamecontroller.fill", "film.fill", "tv.fill", "music.note", "headphones",
            "ticket.fill", "theatermasks.fill", "book.fill", "paintpalette.fill",
            "camera.fill", "sportscourt.fill", "figure.run", "dumbbell.fill",
        ]),
        Section(title: "Salute", symbols: [
            "heart.fill", "cross.case.fill", "pills.fill", "stethoscope", "bandage.fill",
            "brain.head.profile", "figure.mind.and.body",
        ]),
        Section(title: "Tecnologia e studio", symbols: [
            "iphone", "laptopcomputer", "desktopcomputer", "applewatch", "printer.fill",
            "keyboard", "graduationcap.fill", "books.vertical.fill", "pencil", "backpack.fill",
        ]),
        Section(title: "Abbonamenti e servizi", symbols: [
            "arrow.triangle.2.circlepath", "repeat", "calendar", "play.rectangle.fill",
            "music.note.list", "cloud.fill", "newspaper.fill", "phone.fill", "envelope.fill",
        ]),
        Section(title: "Altro", symbols: [
            "ellipsis.circle.fill", "questionmark.circle.fill", "pawprint.fill", "person.fill",
            "person.2.fill", "figure.and.child.holdinghands", "star.fill", "flag.fill",
            "trophy.fill", "sparkles", "sun.max.fill", "umbrella.fill",
            "arrow.uturn.backward.circle.fill", "plus.circle.fill", "doc.text.fill",
        ]),
    ]

    /// Icone suggerite per i conti.
    static let accountSymbols: [String] = [
        "creditcard.fill", "banknote.fill", "building.columns.fill", "wallet.pass.fill",
        "chart.line.uptrend.xyaxis", "eurosign.circle.fill", "briefcase.fill", "giftcard.fill",
        "house.fill", "car.fill", "airplane", "graduationcap.fill", "gamecontroller.fill",
        "heart.fill", "star.fill", "person.fill", "lock.fill", "shippingbox.fill",
    ]
}

/// Colori proposti per categorie e conti (si può anche scegliere un colore personalizzato).
enum ColorPalette {
    static let hexes: [String] = [
        "#4F46E5", "#3B82F6", "#0EA5E9", "#06B6D4", "#14B8A6", "#16A34A",
        "#84CC16", "#EAB308", "#F59E0B", "#F97316", "#EF4444", "#F43F5E",
        "#EC4899", "#D946EF", "#8B5CF6", "#A16207", "#64748B", "#94A3B8",
    ]
}
