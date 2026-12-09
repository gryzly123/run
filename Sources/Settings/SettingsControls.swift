import SwiftUI

/// A setting's name with a smaller explanation under it.
struct DescribedLabel: View {
    let title: LocalizedStringKey
    let description: LocalizedStringKey?

    init(_ title: LocalizedStringKey, description: LocalizedStringKey?) {
        self.title = title
        self.description = description
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            if let description {
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// A number field with a stepper beside it; values typed outside `range` are pulled back into it.
struct NumberStepperField: View {
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        let clampedValue = Binding(
            get: { value },
            set: { value = $0.clamped(to: range) }
        )
        HStack {
            TextField("", value: clampedValue, format: .number)
                .frame(width: 56)
                .multilineTextAlignment(.trailing)
            Stepper("", value: clampedValue, in: range)
                .labelsHidden()
        }
    }
}

/// A pop-up menu with the chosen option's description under it. Every description is laid out but only the
/// chosen one shown, so the row keeps the height of the longest and nothing below it moves when the choice changes.
struct DescribedMenuPicker<Option: Hashable & CaseIterable>: View where Option.AllCases: RandomAccessCollection {
    let title: LocalizedStringKey
    @Binding var selection: Option
    let name: (Option) -> String
    let description: (Option) -> String

    init(
        _ title: LocalizedStringKey,
        selection: Binding<Option>,
        name: @escaping (Option) -> String,
        description: @escaping (Option) -> String
    ) {
        self.title = title
        _selection = selection
        self.name = name
        self.description = description
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Picker(title, selection: $selection) {
                ForEach(Array(Option.allCases), id: \.self) { option in
                    Text(verbatim: name(option)).tag(option)
                }
            }
            .pickerStyle(.menu)
            ZStack(alignment: .topLeading) {
                ForEach(Array(Option.allCases), id: \.self) { option in
                    Text(verbatim: description(option))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .opacity(option == selection ? 1 : 0)
                        .accessibilityHidden(option != selection)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}

extension View {
    /// The layout every settings pane shares: a grouped form sized to its content.
    func settingsPaneLayout() -> some View {
        formStyle(.grouped)
            .scrollDisabled(true)
            .frame(width: 400)
            .fixedSize()
    }
}

extension Binding where Value: OptionSet, Value.Element == Value {
    /// Whether `member` is in the set, as a switch that adds or removes it.
    func contains(_ member: Value) -> Binding<Bool> {
        Binding<Bool>(
            get: { wrappedValue.contains(member) },
            set: { isOn in
                if isOn {
                    wrappedValue.insert(member)
                } else {
                    wrappedValue.remove(member)
                }
            }
        )
    }
}
