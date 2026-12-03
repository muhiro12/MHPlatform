import Foundation
import MHFilePackage
import Testing

struct ExportFilenameTests {
    @Test
    func suggestsLocalDateAndNumericOffsetWithoutExtension() throws {
        let zone = try #require(TimeZone(identifier: "Asia/Kathmandu"))
        let instant = Date(timeIntervalSince1970: -1)
        #expect(MHExportFilename.stem(appName: "Journal", exportedAt: instant, timeZone: .gmt)
                    == "Journal-Export-1969-12-31_23-59-59+0000")
        // Use a modern date for Nepal's current quarter-hour offset.
        let modernInstant = Date(timeIntervalSince1970: 1_704_067_199)
        #expect(MHExportFilename.stem(appName: "Journal", exportedAt: modernInstant, timeZone: zone)
                    == "Journal-Export-2024-01-01_05-44-59+0545")
    }

    @Test
    func distinguishesRepeatedLocalHourAtDaylightSavingTransition() throws {
        let zone = try #require(TimeZone(identifier: "America/New_York"))
        let first = Date(timeIntervalSince1970: 1_730_611_800)
        let second = first.addingTimeInterval(3_600)
        #expect(MHExportFilename.stem(appName: "Journal", exportedAt: first, timeZone: zone)
                    == "Journal-Export-2024-11-03_01-30-00-0400")
        #expect(MHExportFilename.stem(appName: "Journal", exportedAt: second, timeZone: zone)
                    == "Journal-Export-2024-11-03_01-30-00-0500")
    }
}
