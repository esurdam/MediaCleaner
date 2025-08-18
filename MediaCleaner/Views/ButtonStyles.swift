import SwiftUI

// MARK: - macOS Button Style
struct MacOSButtonStyle: ButtonStyle {
    enum Style {
        case primary, secondary, constructive, destructive
        
        var backgroundColor: Color {
            switch self {
            case .primary: return Color(NSColor.controlAccentColor)
            case .secondary: return Color(NSColor.controlBackgroundColor)
            case .constructive: return Color(NSColor.systemGreen)
            case .destructive: return Color(NSColor.systemRed)
            }
        }
        
        var foregroundColor: Color {
            switch self {
            case .primary: return Color(NSColor.alternateSelectedControlTextColor)
            case .secondary: return Color(NSColor.controlTextColor)
            case .constructive, .destructive: return .white
            }
        }
        
        var pressedBackgroundColor: Color {
            switch self {
            case .primary: return Color(NSColor.controlAccentColor).opacity(0.8)
            case .secondary: return Color(NSColor.controlBackgroundColor).opacity(0.6)
            case .constructive: return Color(NSColor.systemGreen).opacity(0.8)
            case .destructive: return Color(NSColor.systemRed).opacity(0.8)
            }
        }
    }
    
    let style: Style
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(configuration.isPressed ? style.pressedBackgroundColor : style.backgroundColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color(NSColor.separatorColor), lineWidth: 0.5)
                    )
            )
            .foregroundColor(style.foregroundColor)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}