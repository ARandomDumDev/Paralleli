// SPDX-License-Identifier: GPL-2.0-or-later
import SwiftUI

enum Palette {
    static let background = Color(red: 0.025, green: 0.055, blue: 0.095)
    static let card = Color(red: 0.055, green: 0.105, blue: 0.16)
    static let hairline = Color(red: 0.15, green: 0.25, blue: 0.34)
    static let accent = Color(red: 0.33, green: 0.76, blue: 0.91)
    static let ready = Color(red: 0.35, green: 0.82, blue: 0.78)
    static let secondaryText = Color(red: 0.58, green: 0.69, blue: 0.78)
}

extension View {
    /// Liquid Glass where the system has it (iOS 26 and later), a thin material before that.
    @ViewBuilder
    func glass<S: Shape>(in shape: S, interactive: Bool = false) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
        } else {
            self.plainGlass(in: shape)
        }
        #else
        self.plainGlass(in: shape)
        #endif
    }

    private func plainGlass<S: Shape>(in shape: S) -> some View {
        self
            .background(.ultraThinMaterial, in: shape)
            .overlay(shape.stroke(Color.white.opacity(0.14), lineWidth: 0.5))
    }
}

/// A round control that floats beside or over the Windows picture.
struct GlassButton: View {
    let symbol: String
    let label: String
    var active = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(active ? Palette.accent : Color.white)
                .frame(width: 40, height: 40)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glass(in: Circle(), interactive: true)
        .accessibilityLabel(label)
    }
}
