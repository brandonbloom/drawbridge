import Foundation
import Testing

@testable import CalendarViews

@Suite struct CalendarViewsTests {
  private func lines(_ feed: String) -> [String] {
    feed.replacingOccurrences(of: "\r\n ", with: "").components(separatedBy: "\r\n")
  }

  @Test(arguments: CalendarView.allCases)
  func completeFeed(_ view: CalendarView) throws {
    let feed = try view.fixture()
    #expect(try view.fixture() == feed)
    #expect(feed.hasPrefix("BEGIN:VCALENDAR\r\nVERSION:2.0\r\n"))
    #expect(feed.hasSuffix("END:VCALENDAR\r\n"))
    #expect(!feed.contains("X7K2PQ"))
    #expect(!feed.contains("4829"))
    #expect(!feed.contains("632951"))
    #expect(try view.annotatedFixture().detectorIDs.count == (view == .agenda ? 2 : 0))
    #expect(!feed.contains("DESCRIPTION"))
    #expect(view.sourcePreview.contains("X7K2PQ"))
    let rows = lines(feed)
    #expect(rows.allSatisfy { !$0.contains("\n") && !$0.contains("\r") })
    #expect(rows.contains("DTSTAMP:20260307T120000Z"))
    var sample = CalendarSnapshot.sample
    sample.events[0].notes = "Private replacement"
    sample.events.reverse()
    #expect(try view.render(sample) == feed)
    sample.complete = false
    sample.events = []
    #expect(throws: CalendarError.incompleteCoverage) { try view.render(sample) }
  }

  @Test func titleMaskingAndStableIDs() throws {
    let feed = try CalendarView.agenda.fixture()
    let rows = lines(feed)
    #expect(rows.contains("SUMMARY:Flight UA123 · Confirmation •••"))
    #expect(rows.contains("SUMMARY:Check in\\, gate B"))
    let ids = rows.filter { $0.hasPrefix("UID:") }
    #expect(Set(ids).count == 5)
    let availability = try CalendarView.availability.fixture()
    #expect(ids.allSatisfy { !availability.contains($0) })
    var sample = CalendarSnapshot.sample
    sample.events[0].title = "Flight UA123 · Confirmation AB12CD"
    #expect(try CalendarView.agenda.render(sample) == feed)
    sample.events[0].title = "Changed"
    #expect(try lines(CalendarView.agenda.render(sample)).filter { $0.hasPrefix("UID:") } == ids)
    sample.events.append(sample.events[0])
    #expect(throws: CalendarError.duplicateID) { try CalendarView.agenda.render(sample) }
  }

  @Test func availabilityHasNoEventProvenance() throws {
    let view = CalendarView.availability
    let feed = try view.fixture()
    #expect(!feed.contains("SUMMARY"))
    #expect(!feed.contains("VEVENT"))
    #expect(
      lines(feed).filter { $0.hasPrefix("FREEBUSY;") } == [
        "FREEBUSY;FBTYPE=FREE:20260307T130000Z/20260307T140000Z",
        "FREEBUSY;FBTYPE=FREE:20260307T150000Z/20260307T160000Z",
        "FREEBUSY;FBTYPE=FREE:20260307T163000Z/20260308T150000Z",
        "FREEBUSY;FBTYPE=FREE:20260308T153000Z/20260309T170000Z",
        "FREEBUSY;FBTYPE=FREE:20260309T173000Z/20260310T180000Z",
      ])
    var sample = CalendarSnapshot.sample
    sample.events.removeLast()
    sample.events[0].title = String(repeating: "!", count: 65_537)
    #expect(try view.render(sample) == feed)
    #expect(throws: (any Error).self) { try CalendarView.agenda.render(sample) }
  }

  @Test func cancellationsAndWindowEdges() throws {
    var sample = CalendarSnapshot.sample
    let view = CalendarView.availability
    sample.series = []
    let start = sample.window.lowerBound
    let end = sample.window.upperBound
    let middle = start.addingTimeInterval(3600)
    sample.events[0].period = start.addingTimeInterval(-1)..<middle
    sample.events[1].period = middle..<end.addingTimeInterval(1)
    #expect(try !view.render(sample).contains("FREEBUSY;"))
    sample.events[0].cancelled = true
    sample.events[1].period = end..<end.addingTimeInterval(1)
    let feed = try view.render(sample)
    #expect(feed.contains("FREEBUSY;FBTYPE=FREE:20260307T130000Z/20260310T180000Z"))
    #expect(try !CalendarView.agenda.render(sample).contains("VEVENT"))
    sample.events = []
    #expect(try view.render(sample) == feed)
  }

  @Test func localSeriesExpandsBeforeFiltering() throws {
    var sample = CalendarSnapshot.sample
    var series = sample.series[0]
    let expanded = try series.occurrences()
    #expect(
      expanded.map { $0.period.lowerBound.ical } == [
        "20260307T160000Z", "20260308T150000Z", "20260309T170000Z",
      ])
    series.slots[2].change = .scheduled
    series.slots[3].change = .scheduled
    let original = try series.occurrences()
    #expect(original[2].period.lowerBound.ical == "20260309T150000Z")
    #expect(original[2].agendaID == expanded[2].agendaID)
    #expect(original[3].period.lowerBound.ical == "20260310T150000Z")

    sample.window = expanded[2].period
    let feed = try CalendarView.agenda.render(sample)
    #expect(feed.contains("SUMMARY:Studio practice · Meeting passcode •••"))
    #expect(try !CalendarView.availability.render(sample).contains("FREEBUSY;"))
    sample.window = original[2].period
    #expect(try !CalendarView.agenda.render(sample).contains("VEVENT"))
    sample.window = original[3].period
    #expect(try !CalendarView.agenda.render(sample).contains("VEVENT"))
  }

  @Test(arguments: CalendarView.allCases)
  func invalidWallTimesBlockPublication(_ view: CalendarView) throws {
    var sample = CalendarSnapshot.sample
    sample.series[0].hour = 2
    sample.series[0].minute = 30
    #expect(throws: CalendarError.invalidLocalTime) { try view.render(sample) }
    sample.series[0].firstDay = DateComponents(year: 2026, month: 11, day: 1)
    sample.series[0].hour = 1
    #expect(throws: CalendarError.invalidLocalTime) { try view.render(sample) }
    sample.series[0].slots[0].change = .cancelled
    _ = try view.render(sample)
  }

  @Test func escapesAndFoldsWithoutSplittingUTF8() throws {
    var sample = CalendarSnapshot.sample
    let longTitle = String(repeating: "⛵️", count: 75)
    sample.events[0].title = "A,B;C\\D\r\nATTENDEE:example\r" + longTitle
    let feed = try CalendarView.agenda.render(sample)
    #expect(feed.components(separatedBy: "\r\n").allSatisfy { $0.utf8.count <= 75 })
    #expect(lines(feed).contains("SUMMARY:A\\,B\\;C\\\\D\\nATTENDEE:example\\n" + longTitle))
    #expect(!feed.contains("\r\nATTENDEE:"))
    sample.events[0].title = "Bad\u{0}title"
    #expect(throws: CalendarError.invalidText) { try CalendarView.agenda.render(sample) }
  }
}
