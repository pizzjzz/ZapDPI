import SwiftUI
import UIKit

/// Плавающий закруглённый таб-бар C0RDPI.
///
/// На iOS 26+ используется системный Liquid Glass: `GlassEffectContainer`
/// сливает капсулы вкладок в единую стеклянную полосу, а выделенная вкладка
/// получает тонированное интерактивное стекло и морфится при переключении.
/// На iOS 17–25 — аккуратный фолбэк на `.ultraThinMaterial`.
struct GlassTabBar: View {
    @Binding var selection: AppTab

    var body: some View {
        if #available(iOS 26.0, *) {
            LiquidGlassBar(selection: $selection)
        } else {
            MaterialBar(selection: $selection)
        }
    }
}

// MARK: - iOS 26+ Liquid Glass

@available(iOS 26.0, *)
private struct LiquidGlassBar: View {
    @Binding var selection: AppTab
    @Namespace private var namespace

    private var animation: Animation {
        .spring(response: 0.42, dampingFraction: 0.84)
    }

    var body: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(AppTab.allCases) { tab in
                    item(for: tab)
                }
            }
            .padding(6)
        }
        .padding(.horizontal, 18)
        .animation(animation, value: selection)
    }

    private func item(for tab: AppTab) -> some View {
        let selected = selection == tab

        return Button {
            guard !selected else { return }
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(animation) {
                selection = tab
            }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: tab.icon)
                    .font(.system(size: 19, weight: selected ? .semibold : .regular))
                    .contentTransition(.symbolEffect(.replace))

                Text(tab.title)
                    .font(.system(size: 10, weight: selected ? .semibold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(selected ? Color.primary : Color.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(
            selected
                ? Glass.regular.tint(Color.accentColor).interactive()
                : Glass.regular.interactive(),
            in: Capsule()
        )
        .glassEffectID(tab, in: namespace)
    }
}

// MARK: - iOS 17–25 fallback

private struct MaterialBar: View {
    @Binding var selection: AppTab
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 2) {
            ForEach(AppTab.allCases) { tab in
                item(for: tab)
            }
        }
        .padding(6)
        .background(
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(Color.white.opacity(0.16), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.22), radius: 20, x: 0, y: 10)
        )
        .padding(.horizontal, 18)
        .animation(.spring(response: 0.36, dampingFraction: 0.85), value: selection)
    }

    private func item(for tab: AppTab) -> some View {
        let selected = selection == tab

        return Button {
            guard !selected else { return }
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(.spring(response: 0.36, dampingFraction: 0.85)) {
                selection = tab
            }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: tab.icon)
                    .font(.system(size: 19, weight: selected ? .semibold : .regular))

                Text(tab.title)
                    .font(.system(size: 10, weight: selected ? .semibold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(selected ? Color.primary : Color.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background {
                if selected {
                    Capsule(style: .continuous)
                        .fill(Color.accentColor.opacity(0.18))
                        .matchedGeometryEffect(id: "selection", in: namespace)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
