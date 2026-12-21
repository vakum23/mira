import CoreGraphics

extension TimeLanes {
    /// How many things a schedule shows side by side in `room` points: as many as each still hold
    /// a whole short word with the block's insets. A fixed 120 points kept a narrow window (and the
    /// small phone) to one, so a 9:15 task hid behind "+1" on a 9:00 event (UX final recheck F4).
    public static func most(room: CGFloat, word: CGFloat) -> Int {
        Swift.max(1, Int(room / Swift.max(90, word + 34)))
    }
}

extension TimeLanes {
    /// The first column's share of the width for each thing placed two side by side. Where every
    /// first-column thing in a run of overlaps is a block and every second-column one is a line
    /// (a task with its time and box), or the other way round, the line gets `favour` of the
    /// width; otherwise they share half and half. At large text a 9:15 task beside a 9:00 event
    /// kept one word of its title (UI final recheck R10).
    /// - Parameters: `wantsRoom[i]` is true for a line, false for a block.
    public static func firstShare(_ spans: [Range<Int>], places: [Place], wantsRoom: [Bool], favour: Double) -> [Double] {
        var out = Array(repeating: 0.5, count: spans.count)
        guard favour != 0.5 else { return out }
        let pairs = spans.indices.filter { places[$0].of == 2 && places[$0].lane != nil }
            .sorted { (spans[$0].lowerBound, $0) < (spans[$1].lowerBound, $1) }
        var run: [Int] = [], reach = Int.min
        func close() {
            let first = run.filter { places[$0].lane == 0 }, second = run.filter { places[$0].lane == 1 }
            guard !first.isEmpty, !second.isEmpty else { return }
            let share: Double? =
                first.allSatisfy({ !wantsRoom[$0] }) && second.allSatisfy({ wantsRoom[$0] }) ? 1 - favour
                : first.allSatisfy({ wantsRoom[$0] }) && second.allSatisfy({ !wantsRoom[$0] }) ? favour : nil
            if let share { for i in run { out[i] = share } }
        }
        for i in pairs {
            if spans[i].lowerBound >= reach, !run.isEmpty { close(); run = [] }
            run.append(i)
            reach = Swift.max(reach, spans[i].upperBound)
        }
        close()
        return out
    }

    /// Where a column starts and how wide it is, of `width` shared by `of` columns `gap` apart.
    public static func column(lane: Int, of: Int, width: CGFloat, gap: CGFloat, firstShare: Double = 0.5) -> (x: CGFloat, width: CGFloat) {
        guard of > 1 else { return (0, width) }
        let room = width - gap * CGFloat(of - 1)
        if of == 2 {
            let a = room * CGFloat(firstShare)
            return lane == 0 ? (0, a) : (a + gap, room - a)
        }
        let w = room / CGFloat(of)
        return (CGFloat(lane) * (w + gap), w)
    }
}
