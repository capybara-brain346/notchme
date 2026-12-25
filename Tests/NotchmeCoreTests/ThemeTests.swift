import Testing
import Foundation
@testable import NotchmeCore

struct ThemeTests {
    func parse(_ json: String) -> Result<ThemeValues, ThemeError> {
        ThemeParser.parse(Data(json.utf8)) { $0 == "Menlo" }
    }

    func errors(_ json: String) -> [String] {
        guard case .failure(let error) = parse(json) else { return [] }

        return error.lines
    }

    @Test func anEmptyObjectIsTheDefaultsAndAKeyOverridesOne() throws {
        // This also proves that the defaults pass the contrast rules.
        #expect(try parse("{}").get() == ThemeValues())

        var expected = ThemeValues()
        expected.textColor = 0xFFFFFF
        expected.rowHeight = 48
        expected.monoFont = "Menlo"

        #expect(try parse(##"{"textColor":"#ffffff","rowHeight":48,"monoFont":"Menlo"}"##).get() == expected)
    }

    @Test func oneBadValueRejectsAllAndNamesTheKey() {
        let lines = errors(##"{"textColor":"#FFFFFF","cardColor":"#12345","bodyFontSize":true,"rowHeight":99,"font":"Webdings","layout":1}"##)

        #expect(lines.map { $0.prefix { $0 != ":" } } == ["bodyFontSize", "cardColor", "font", "layout", "rowHeight"])
        #expect(errors("[]") == ["theme.json: not a JSON object"])
    }

    @Test func lowContrastIsRejected() {
        // A command in the color of its box.
        #expect(errors(##"{"textColor":"#000000"}"##).first?.hasPrefix("textColor: contrast 1 on backgroundColor") == true)
    }
}
