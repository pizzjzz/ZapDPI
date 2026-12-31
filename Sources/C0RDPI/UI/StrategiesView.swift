import SwiftUI
import UIKit
import SwByeDPI

struct StrategiesView: View {
    @EnvironmentObject private var settings: AppSettings

    @State private var search = ""

    private var filteredStrategies: [SBDStrategy] {
        let all = AppSettings.builtInStrategies
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return all }
        return all.filter {
            $0.cmdArgsLine.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                customStrategyCard
                domainsCard
                argsPreviewCard
                builtInListCard
                Spacer(minLength: 96)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Стратегии")
                .font(.system(size: 32, weight: .heavy, design: .rounded))
            Text("Аргументы ByeDPI для обхода DPI — из встроенного набора SwByeDPI или свои")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Своя стратегия

    private var customStrategyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: $settings.useCustomStrategy) {
                Label("Своя командная строка", systemImage: "slider.horizontal.3")
                    .font(.subheadline.weight(.semibold))
            }
            .tint(.accentColor)

            if settings.useCustomStrategy {
                TextEditor(text: $settings.customCommandLine)
                    .font(.system(size: 12, design: .monospaced))
                    .frame(minHeight: 92)
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color(.tertiarySystemGroupedBackground))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.white.opacity(0.12), lineWidth: 1)
                    )
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)

                Text("Например: `-d1 -s1 -q1 -Y -Ar -s5 -o1+s -At -f-1 -r1+s`")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(16)
        .background(cardBackground)
    }

    // MARK: - Домены

    private var domainsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Домены для обхода", systemImage: "globe")
                .font(.subheadline.weight(.semibold))

            TextField("youtube.com, discord.com, …", text: $settings.bypassDomains, axis: .vertical)
                .font(.system(size: 13, design: .monospaced))
                .lineLimit(2...5)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(.tertiarySystemGroupedBackground))
                )

            Text("Библиотека сама превратит список в аргумент `--hosts` и оставит домены второго уровня. Пусто — стратегия применяется ко всему трафику.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(cardBackground)
    }

    // MARK: - Итоговые аргументы

    private var argsPreviewCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Аргументы запуска ядра", systemImage: "terminal")
                .font(.subheadline.weight(.semibold))

            Text(settings.launchArguments().joined(separator: " "))
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .background(cardBackground)
    }

    // MARK: - Встроенный список

    private var builtInListCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Встроенные стратегии", systemImage: "list.bullet.rectangle")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(AppSettings.builtInStrategies.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                TextField("Поиск аргументов", text: $search)
                    .font(.subheadline)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if !search.isEmpty {
                    Button {
                        search = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(.tertiarySystemGroupedBackground))
            )

            if filteredStrategies.isEmpty {
                Text("Ничего не найдено")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(filteredStrategies.enumerated()), id: \.element.id) { index, strategy in
                        strategyRow(index: index + 1, strategy: strategy)
                    }
                }
            }
        }
        .padding(16)
        .background(cardBackground)
    }

    private func strategyRow(index: Int, strategy: SBDStrategy) -> some View {
        let selected = !settings.useCustomStrategy
            && settings.selectedStrategyLine == strategy.cmdArgsLine

        return Button {
            settings.useCustomStrategy = false
            settings.selectedStrategyLine = strategy.cmdArgsLine
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Text("\(index)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(selected ? Color.white : Color.secondary)
                    .frame(width: 24, height: 24)
                    .background(
                        Circle().fill(selected ? Color.accentColor : Color(.tertiarySystemFill))
                    )

                Text(strategy.cmdArgsLine)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(selected ? Color.primary : Color.secondary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18))
                    .foregroundStyle(selected ? Color.accentColor : Color.secondary.opacity(0.4))
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(selected ? Color.accentColor.opacity(0.10) : Color(.tertiarySystemGroupedBackground))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(selected ? Color.accentColor.opacity(0.35) : .clear, lineWidth: 1)
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(Color(.secondarySystemGroupedBackground))
            .shadow(color: Color.black.opacity(0.05), radius: 12, x: 0, y: 5)
    }
}
