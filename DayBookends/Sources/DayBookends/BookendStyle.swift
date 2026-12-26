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
                Color(red: 1.00, green: 0.86, blue: 0.74), Color(red: 1.00, green: 0.78, blue: 0.80), Color(red: 0.86, green: 0.80, blue: 1.00),
                Color(red: 1.00, green: 0.74, blue: 0.62), Color(red: 1.00, green: 0.90, blue: 0.86), Color(red: 0.72, green: 0.84, blue: 1.00),
                Color(red: 0.98, green: 0.66, blue: 0.70), Color(red: 0.94, green: 0.80, blue: 0.96), Color(red: 0.62, green: 0.80, blue: 0.98),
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
            return [Color(red: 1.00, green: 0.84, blue: 0.72), Color(red: 0.98, green: 0.74, blue: 0.82), Color(red: 0.70, green: 0.82, blue: 1.00)]
        case .night:
            return [Color(red: 0.05, green: 0.06, blue: 0.18), Color(red: 0.16, green: 0.11, blue: 0.36), Color(red: 0.03, green: 0.05, blue: 0.14)]
        }
    }

    var ink: LinearGradient {
        switch self {
        case .morning:
            return LinearGradient(
                colors: [Color(red: 0.36, green: 0.22, blue: 0.52), Color(red: 0.80, green: 0.32, blue: 0.46), Color(red: 0.96, green: 0.52, blue: 0.30)],
                startPoint: .leading, endPoint: .trailing)
        case .night:
            return LinearGradient(
                colors: [Color(red: 0.80, green: 0.86, blue: 1.00), Color(red: 1.00, green: 0.96, blue: 0.84), Color(red: 0.84, green: 0.78, blue: 1.00)],
                startPoint: .leading, endPoint: .trailing)
        }
    }

    var secondaryText: Color {
        self == .night ? .white.opacity(0.85) : Color(red: 0.30, green: 0.20, blue: 0.40).opacity(0.85)
    }
}
