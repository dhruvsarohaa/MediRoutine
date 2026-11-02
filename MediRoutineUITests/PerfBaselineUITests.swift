//
//  PerfBaselineUITests.swift
//  MediRoutineUITests
//
//  Repeatable measurement harness for the perf/smoothness work.
//  - testCaptureVisualBaseline: screenshots every screen/state into $PERF_SCREENSHOT_DIR
//  - testPerf*: XCTest performance metrics per flow (hitches, clock, CPU, memory)
//  Never taps the SOS trigger.
//

import XCTest

final class PerfBaselineUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments += ["-noSplash"]
    }

    // MARK: - Helpers

    private var screenshotDir: URL? {
        guard let path = ProcessInfo.processInfo.environment["PERF_SCREENSHOT_DIR"], !path.isEmpty else { return nil }
        let url = URL(fileURLWithPath: path, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Lets transitions and one-shot animations settle so screenshots are comparable run to run.
    private func settle(_ seconds: TimeInterval = 1.6) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func snap(_ name: String) {
        settle()
        let shot = XCUIScreen.main.screenshot()
        if let dir = screenshotDir {
            try? shot.pngRepresentation.write(to: dir.appendingPathComponent("\(name).png"))
        }
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func element(containing text: String) -> XCUIElement {
        let predicate = NSPredicate(format: "label CONTAINS[c] %@", text)
        let button = app.buttons.matching(predicate).firstMatch
        if button.exists { return button }
        return app.descendants(matching: .any).matching(predicate).firstMatch
    }

    @discardableResult
    private func tap(_ text: String, timeout: TimeInterval = 4) -> Bool {
        let el = element(containing: text)
        guard el.waitForExistence(timeout: timeout) else {
            XCTFail("Could not find element containing '\(text)'")
            return false
        }
        if !el.isHittable {
            // Bring it into view on the current scroll view.
            for _ in 0..<6 where !el.isHittable { app.swipeUp() }
        }
        el.tap()
        return true
    }

    private func dismissSheet() {
        let done = app.buttons["Done"].firstMatch
        if done.waitForExistence(timeout: 1.5), done.isHittable {
            done.tap()
        } else {
            app.swipeDown(velocity: .fast)
        }
        settle(0.9)
    }

    private func goToTab(_ title: String) {
        let tab = app.buttons.matching(NSPredicate(format: "label == %@", title)).firstMatch
        if tab.waitForExistence(timeout: 3) { tab.tap() } else { tap(title) }
    }

    private func scrollToTop() {
        for _ in 0..<4 { app.swipeDown() }
    }

    // MARK: - Visual baseline

    @MainActor
    func testCaptureVisualBaseline() throws {
        app.launch()
        settle(2.5)

        // Home
        snap("01_home_top")
        app.swipeUp(); snap("02_home_scrolled_1")
        app.swipeUp(); snap("03_home_scrolled_2")
        scrollToTop()

        // Home sheets
        let homeSheets: [(String, String)] = [
            ("SOS", "10_sheet_sos"),
            ("Govt Schemes", "11_sheet_govt_schemes"),
            ("Insurance", "12_sheet_insurance"),
            ("Save on Meds", "13_sheet_savings"),
            ("Diet Plan", "14_sheet_diet"),
        ]
        for (label, name) in homeSheets {
            scrollToTop()
            if tap(label) {
                snap(name)
                dismissSheet()
            }
        }

        // AI Scanner (center dock button)
        scrollToTop()
        if tap("AI Scan") {
            settle(3.0) // auto scan animation on appear
            snap("20_scanner_prescription_result")
            app.swipeUp(); snap("21_scanner_scrolled")
            app.swipeDown()
            if tap("Medicine Box") { snap("22_scanner_medicine_box") }
            dismissSheet()
        }

        // Tabs
        goToTab("Schedule"); snap("30_tab_schedule")
        app.swipeUp(); snap("31_tab_schedule_scrolled")
        goToTab("Doctors"); snap("32_tab_doctors")
        app.swipeUp(); snap("33_tab_doctors_scrolled")
        goToTab("Profile"); snap("34_tab_profile")
        app.swipeUp(); snap("35_tab_profile_scrolled")

        // Vault + Family via Home cards
        goToTab("Home"); scrollToTop()
        if tap("Med Vault") { snap("36_tab_vault") }
        goToTab("Home"); scrollToTop()
        if tap("Family Sync") { snap("37_tab_family") }
        goToTab("Home"); scrollToTop()
        snap("39_home_returned")
    }

    // MARK: - Performance flows

    private var hitchMetrics: [XCTMetric] {
        [XCTOSSignpostMetric.scrollDecelerationMetric,
         XCTClockMetric(),
         XCTCPUMetric(application: app),
         XCTMemoryMetric(application: app)]
    }

    private var options: XCTMeasureOptions {
        let o = XCTMeasureOptions()
        o.iterationCount = 5
        return o
    }

    @MainActor
    func testPerfHomeScroll() throws {
        app.launch(); settle(2.0)
        measure(metrics: hitchMetrics, options: options) {
            app.swipeUp(velocity: .fast)
            app.swipeUp(velocity: .fast)
            app.swipeDown(velocity: .fast)
            app.swipeDown(velocity: .fast)
        }
    }

    @MainActor
    func testPerfScheduleScroll() throws {
        app.launch(); settle(2.0)
        goToTab("Schedule"); settle(1.0)
        measure(metrics: hitchMetrics, options: options) {
            app.swipeUp(velocity: .fast)
            app.swipeDown(velocity: .fast)
        }
    }

    @MainActor
    func testPerfProfileScroll() throws {
        app.launch(); settle(2.0)
        goToTab("Profile"); settle(1.0)
        measure(metrics: hitchMetrics, options: options) {
            app.swipeUp(velocity: .fast)
            app.swipeUp(velocity: .fast)
            app.swipeDown(velocity: .fast)
            app.swipeDown(velocity: .fast)
        }
    }

    @MainActor
    func testPerfTabSwitching() throws {
        app.launch(); settle(2.0)
        measure(metrics: [XCTClockMetric(), XCTCPUMetric(application: app), XCTMemoryMetric(application: app)], options: options) {
            for tab in ["Schedule", "Doctors", "Profile", "Home"] {
                goToTab(tab)
            }
        }
    }

    @MainActor
    func testPerfScannerSheet() throws {
        app.launch(); settle(2.0)
        measure(metrics: [XCTOSSignpostMetric.navigationTransitionMetric, XCTClockMetric(), XCTCPUMetric(application: app), XCTMemoryMetric(application: app)], options: options) {
            tap("AI Scan")
            settle(2.5)
            app.swipeUp(velocity: .fast)
            dismissSheet()
        }
    }

    @MainActor
    func testPerfSheetPresentDismiss() throws {
        app.launch(); settle(2.0)
        measure(metrics: [XCTOSSignpostMetric.navigationTransitionMetric, XCTClockMetric(), XCTCPUMetric(application: app)], options: options) {
            for label in ["Govt Schemes", "Insurance", "Diet Plan"] {
                scrollToTop()
                tap(label)
                settle(0.8)
                dismissSheet()
            }
        }
    }

    @MainActor
    func testPerfColdLaunch() throws {
        measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: true)]) {
            app.launch()
        }
    }
}
