import XCTest
import StoreKitTest

/// Walks through the main screens and saves screenshots for each language.
/// PNGs go to $SCREENSHOT_DIR (set via TEST_RUNNER_SCREENSHOT_DIR) and to the test result as attachments.
final class ScreenshotTests: XCTestCase {
    struct Lang {
        let code: String
        let locale: String
        let contract: String
        let medical: String
        let signer: String
        let add: String
    }

    private var session: SKTestSession?

    override func setUpWithError() throws {
        continueAfterFailure = true
        session = try? SKTestSession(configurationFileNamed: "Products")
        session?.disableDialogs = true
        session?.clearTransactions()
    }

    func test1Swedish() {
        run(Lang(code: "sv", locale: "sv_SE", contract: "Hyresavtal", medical: "Läkarintyg",
                 signer: "Anna Svensson", add: "Lägg till"))
    }

    func test2Turkish() {
        run(Lang(code: "tr", locale: "tr_TR", contract: "Kira sözleşmesi", medical: "Doktor raporu",
                 signer: "Ayşe Yılmaz", add: "Ekle"))
    }

    func test3English() {
        run(Lang(code: "en", locale: "en_SE", contract: "Lease agreement", medical: "Medical certificate",
                 signer: "Anna Smith", add: "Add"))
    }

    // MARK: - Flow

    private func run(_ lang: Lang) {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestSeed", "-AppleLanguages", "(\(lang.code))", "-AppleLocale", lang.locale]
        app.launch()
        let prefix = lang.code

        XCTAssertTrue(element(app, "tool.scan").waitForExistence(timeout: 30), "Home did not appear")
        sleep(1)
        shot("\(prefix)-01-home")

        // Paywall
        tap(element(app, "pro.button"))
        sleep(4)
        shot("\(prefix)-02-paywall")
        tap(element(app, "paywall.close"))
        sleep(1)

        // Merge picker with two selected documents
        tap(element(app, "tool.merge"))
        let rows = app.descendants(matching: .any).matching(identifier: "merge.row")
        if rows.firstMatch.waitForExistence(timeout: 5) {
            rows.element(boundBy: 0).tap()
            if rows.count > 1 { rows.element(boundBy: 1).tap() }
        }
        sleep(1)
        shot("\(prefix)-03-merge")
        tap(element(app, "merge.cancel"))
        sleep(1)

        // Scanned document -> compress to < 2 MB
        openFile(app, lang.medical)
        shot("\(prefix)-04-document")
        tap(element(app, "action.compress"))
        if element(app, "compress.start").waitForExistence(timeout: 5) {
            element(app, "compress.start").tap()
        }
        _ = element(app, "compress.result").waitForExistence(timeout: 120)
        sleep(1)
        shot("\(prefix)-05-compress")
        tap(element(app, "compress.done"))
        sleep(1)
        goBack(app)

        // Contract -> pages
        openFile(app, lang.contract)
        tap(element(app, "action.organize"))
        sleep(2)
        shot("\(prefix)-06-pages")
        goBack(app)
        sleep(1)

        // Contract -> sign, add text, highlight
        tap(element(app, "action.sign"))
        XCTAssertTrue(element(app, "editor.signature").waitForExistence(timeout: 10), "Editor did not appear")
        sleep(1)
        tap(element(app, "editor.signature"))
        let canvas = element(app, "sign.canvas")
        if canvas.waitForExistence(timeout: 5) {
            drawSignature(on: canvas)
            sleep(1)
            shot("\(prefix)-07-signature-pad")
        }
        tap(element(app, "sign.done"))
        sleep(1)

        tap(element(app, "editor.text"))
        let alert = app.alerts.firstMatch
        let field = alert.textFields.firstMatch
        if field.waitForExistence(timeout: 5) {
            field.tap()
            field.typeText("\(lang.signer), 2026-11-27")
            let add = alert.buttons[lang.add]
            if add.exists {
                add.tap()
            } else if alert.buttons.count > 0 {
                alert.buttons.element(boundBy: alert.buttons.count - 1).tap()
            }
        }
        sleep(1)

        tap(element(app, "editor.highlight"))
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.16, dy: 0.255))
            .press(forDuration: 0.1, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.78, dy: 0.275)))
        sleep(1)
        shot("\(prefix)-08-sign")
        tap(element(app, "editor.save"))
        sleep(2)
        goBack(app)
        sleep(1)
        shot("\(prefix)-09-home-after")

        app.terminate()
    }

    // MARK: - Helpers

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        if element.waitForExistence(timeout: 8) {
            element.tap()
        } else {
            XCTFail("Missing element \(element)", file: file, line: line)
        }
    }

    private func openFile(_ app: XCUIApplication, _ name: String) {
        tap(element(app, "file.\(name)"))
        sleep(2)
    }

    private func goBack(_ app: XCUIApplication) {
        let back = app.navigationBars.buttons.element(boundBy: 0)
        if back.waitForExistence(timeout: 5) { back.tap() }
    }

    private func drawSignature(on canvas: XCUIElement) {
        let points: [(CGFloat, CGFloat)] = [
            (0.10, 0.62), (0.16, 0.28), (0.22, 0.70), (0.30, 0.40), (0.36, 0.62),
            (0.44, 0.34), (0.50, 0.66), (0.58, 0.30), (0.64, 0.60), (0.74, 0.42), (0.90, 0.50),
        ]
        for index in 0..<(points.count - 1) {
            let from = canvas.coordinate(withNormalizedOffset: CGVector(dx: points[index].0, dy: points[index].1))
            let to = canvas.coordinate(withNormalizedOffset: CGVector(dx: points[index + 1].0, dy: points[index + 1].1))
            from.press(forDuration: 0.05, thenDragTo: to)
        }
    }

    private func shot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        if let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !dir.isEmpty {
            try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
            let url = URL(fileURLWithPath: dir).appendingPathComponent("\(name).png")
            try? screenshot.pngRepresentation.write(to: url)
        }
    }
}
