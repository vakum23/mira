import Foundation
import Testing
@testable import MiraCore

/// Nebula's repeat strings (Design/nebula-import/importer-spec.md).
@Suite struct NebulaRecurrenceTests {
    let start = LocalDay(iso: "2026-12-17")!   // a Thursday

    @Test func plainWords() {
        #expect(NebulaRecurrence.rules("", start: start).isEmpty)
        #expect(NebulaRecurrence.rules("daily", start: start).first?.rule == .daily)
        #expect(NebulaRecurrence.rules("weekly", start: start).first?.rule == .weekly([.thursday]))
        #expect(NebulaRecurrence.rules("monthly", start: start).first?.rule == .monthly)
        let yearly = NebulaRecurrence.rules("yearly", start: start).first?.rule
        #expect(yearly?.freq == .custom && yearly?.unit == .month && yearly?.every == 12)
    }

    @Test func weekdayMask() {
        #expect(NebulaRecurrence.weekdays(74) == [.tuesday, .thursday, .sunday])
        #expect(NebulaRecurrence.weekdays(127).count == 7)
        #expect(NebulaRecurrence.rules("custom:1:week:127", start: start).first?.rule == .daily)
        #expect(NebulaRecurrence.rules("custom:1:week:74", start: start).first?.rule == .weekly([.tuesday, .thursday, .sunday]))
        let fortnight = NebulaRecurrence.rules("custom:2:week:1", start: start).first?.rule
        #expect(fortnight?.every == 2 && fortnight?.days == [.monday])
        let quarterly = NebulaRecurrence.rules("custom:3:month:0", start: start).first?.rule
        #expect(quarterly?.unit == .month && quarterly?.every == 3)
    }

    @Test func monthDaysBecomeOneRuleEach() {
        let r = NebulaRecurrence.rules("monthdays:1,15", start: start)
        #expect(r.map(\.start.iso) == ["2027-01-01", "2027-01-15"])
        #expect(r.allSatisfy { $0.rule == .monthly })
        #expect(NebulaRecurrence.rules("monthdays:17", start: start).first?.start == start)
    }

    @Test func notANebulaFile() {
        #expect(throws: NebulaBackup.ReadError.notNebula) { try NebulaBackup.read(Data("{\"hello\":1}".utf8)) }
        #expect(throws: NebulaBackup.ReadError.notNebula) { try NebulaBackup.read(Data("not json".utf8)) }
    }
}
