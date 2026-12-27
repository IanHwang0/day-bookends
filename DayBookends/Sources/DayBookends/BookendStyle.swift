import SwiftUI

/// Colors for the two moments. Original palettes, nothing taken from Apple artwork.
enum BookendStyle: Equatable {
    case morning
    case night

    /// 3 x 3 mesh, row by row.
    var meshColors: [Color] {
        switch self {
        case .morning:
            return [
                Color(red: 0.44, green: 0.62, blue: 0.94), Color(red: 0.58, green: 0.62, blue: 0.94), Color(red: 0.72, green: 0.58, blue: 0.90),
                Color(red: 0.76, green: 0.64, blue: 0.90), Color(red: 0.94, green: 0.60, blue: 0.70), Color(red: 0.97, green: 0.62, blue: 0.60),
                Color(red: 1.00, green: 0.74, blue: 0.52), Color(red: 1.00, green: 0.70, blue: 0.50), Color(red: 1.00, green: 0.78, blue: 0.54),
            ]
        case .night:
            return [
                Color(red: 0.05, green: 0.06, blue: 0.16), Color(red: 0.10, green: 0.08, blue: 0.26), Color(red: 0.04, green: 0.10, blue: 0.22),
                Color(red: 0.14, green: 0.10, blue: 0.34), Color(red: 0.20, green: 0.16, blue: 0.42), Color(red: 0.08, green: 0.14, blue: 0.32),
                Color(red: 0.03, green: 0.04, blue: 0.12), Color(red: 0.10, green: 0.06, blue: 0.22), Color(red: 0.02, green: 0.05, blue: 0.14),
            ]
        }
    }

    var fallbackColors: [Color] {
        switch self {
        case .morning:
            return [Color(red: 0.52, green: 0.62, blue: 0.94), Color(red: 0.94, green: 0.60, blue: 0.70), Color(red: 1.00, green: 0.74, blue: 0.52)]
        case .night:
            return [Color(red: 0.05, green: 0.06, blue: 0.18), Color(red: 0.16, green: 0.11, blue: 0.36), Color(red: 0.03, green: 0.05, blue: 0.14)]
        }
    }

    /// The folds in front of the sky, back to front: lit edge, body, deep side.
    var foldColors: [[Color]] {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
        switch self {
        case .morning:
            return [
                [c(1.00, 0.80, 0.52), c(0.99, 0.62, 0.46), c(0.90, 0.42, 0.50)],
                [c(1.00, 0.66, 0.52), c(0.93, 0.42, 0.52), c(0.70, 0.28, 0.58)],
                [c(0.95, 0.52, 0.66), c(0.68, 0.34, 0.70), c(0.42, 0.24, 0.66)],
                [c(0.66, 0.54, 0.94), c(0.38, 0.34, 0.80), c(0.20, 0.20, 0.56)],
            ]
        case .night:
            return [
                [c(0.30, 0.30, 0.62), c(0.16, 0.16, 0.42), c(0.08, 0.08, 0.26)],
                [c(0.34, 0.26, 0.62), c(0.16, 0.12, 0.38), c(0.07, 0.06, 0.22)],
                [c(0.20, 0.28, 0.56), c(0.09, 0.13, 0.34), c(0.04, 0.06, 0.19)],
                [c(0.22, 0.20, 0.48), c(0.07, 0.07, 0.24), c(0.02, 0.03, 0.11)],
            ]
        }
    }

    var ink: LinearGradient {
        switch self {
        case .morning:
            return LinearGradient(
                colors: [.white, Color(red: 1.00, green: 0.97, blue: 0.91)],
                startPoint: .top, endPoint: .bottom)
        case .night:
            return LinearGradient(
                colors: [Color(red: 0.80, green: 0.86, blue: 1.00), Color(red: 1.00, green: 0.96, blue: 0.84), Color(red: 0.84, green: 0.78, blue: 1.00)],
                startPoint: .leading, endPoint: .trailing)
        }
    }

    var letteringShadow: Color {
        self == .night ? .black.opacity(0.45) : Color(red: 0.36, green: 0.08, blue: 0.30).opacity(0.42)
    }

    var secondaryText: Color {
        .white.opacity(self == .night ? 0.85 : 0.96)
    }
}
