import SwiftUI

/// Mira's on/off switch (the prototype's `.sy-tg`): warm grey when off, accent when on, a white
/// knob with a soft shadow. The one switch for Settings and the notebook's More, since sheets and
/// menus use no system toggles (build 13, 3.16). 44 points to tap.
public struct MiraSwitch: View {
    @Binding var isOn: Bool
    let label: String

    public init(_ label: String, isOn: Binding<Bool>) {
        self.label = label
        self._isOn = isOn
    }

    public var body: some View {
        Button { isOn.toggle() } label: { MiraSwitchKnob(isOn: isOn).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .accessibilityValue(isOn ? "On" : "Off")
            .accessibilityAddTraits(.isToggle)
    }
}

/// The switch's drawing alone, for a row that is itself the button.
public struct MiraSwitchKnob: View {
    let isOn: Bool
    public init(isOn: Bool) { self.isOn = isOn }
    public var body: some View {
        Capsule()
            .fill(isOn ? MiraTheme.accent : MiraTheme.Settings.switchOff)
            .frame(width: 46, height: 28)
            .overlay(alignment: isOn ? .trailing : .leading) {
                Circle().fill(Color.white).frame(width: 22, height: 22)
                    .shadow(color: Color.black.opacity(0.25), radius: 3, y: 2)
                    .padding(3)
            }
            .animation(MiraTheme.Motion.spring, value: isOn)
    }
}
