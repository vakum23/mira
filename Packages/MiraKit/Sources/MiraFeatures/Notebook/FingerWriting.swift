import Foundation

/// Finger writing on the iPad page (build 14, 5.68). Off by default, so a palm resting on the
/// page doesn't draw; then only Apple Pencil writes. Kept on this device in its own UserDefaults
/// (like the other device-only choices, "mira.…"), never in the synced planner: another iPad
/// may have a Pencil. Delete everything forgets it with the rest of Mira's keys.
enum FingerWriting {
    static let key = "mira.fingerWriting"
    /// The page has said once "Write with Apple Pencil, or turn on finger writing".
    static let toldKey = "mira.fingerWritingTold"
    static let tip = "Write with Apple Pencil, or turn on finger writing"
    static let switchLabel = "Finger writing"

    /// Who may write on the page; the canvas maps it to PencilKit's drawing policy.
    enum Policy: Equatable { case anyInput, pencilOnly, system }

    static func isOn(_ defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: key) }

    /// iPad: Pencil only unless finger writing is on. Elsewhere (iPhone, the welcome's writing
    /// space) as the system has it. The debug launch flag lets a finger write in the simulator.
    static func policy(isPad: Bool, on: Bool, debugFinger: Bool = false) -> Policy {
        if debugFinger || (isPad && on) { return .anyInput }
        return isPad ? .pencilOnly : .system
    }

    /// Say it once, when a finger drags on the page with a pen tool and finger writing is off.
    static func shouldTell(isPad: Bool, penTool: Bool, on: Bool, told: Bool) -> Bool {
        isPad && penTool && !on && !told
    }
}
