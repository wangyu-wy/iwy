import XCTest

/// 真实模拟器截图：把 App 跑起来，用 XCUITest 逐屏抓图，作为 xcresult 附件。
///
/// 两段用例：
///  - `testCaptureOnboarding` 用 `--iwy-onboarding` 停在引导页
///  - `testCaptureMainScreens` 用 `--iwy-demo` 注入固定样例数据后遍历四个 Tab
///
/// 附件名即输出文件名（CI 里从 xcresult 导出后按名字重命名）。
final class ScreenshotTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - 工具

    private func attach(_ app: XCUIApplication, _ name: String) {
        // 等一拍，让 SwiftUI 动画与图表布局收敛
        Thread.sleep(forTimeInterval: 1.2)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // MARK: - 引导页

    func testCaptureOnboarding() {
        let app = XCUIApplication()
        app.launchArguments = ["--iwy-onboarding"]
        app.launch()

        XCTAssertTrue(app.buttons["继续"].waitForExistence(timeout: 30),
                      "引导页第一页应出现「继续」按钮")
        attach(app, "01-onboarding")
    }

    // MARK: - 主界面四个 Tab

    func testCaptureMainScreens() {
        let app = XCUIApplication()
        app.launchArguments = ["--iwy-demo"]
        app.launch()

        // 今日
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 30),
                      "主界面应出现 TabBar（演示数据未生效？）")
        XCTAssertTrue(app.staticTexts["恢复分"].waitForExistence(timeout: 10),
                      "今日页应渲染恢复分卡，而不是冷启动卡")
        attach(app, "02-today")

        // 趋势 / 手表 / 我的
        let pages: [(tab: String, name: String)] = [
            ("趋势", "03-trends"),
            ("手表", "04-watch"),
            ("我的", "05-profile")
        ]
        for page in pages {
            let button = app.tabBars.buttons[page.tab]
            XCTAssertTrue(button.waitForExistence(timeout: 10), "找不到 Tab「\(page.tab)」")
            button.tap()
            XCTAssertTrue(app.navigationBars[page.tab].waitForExistence(timeout: 10),
                          "「\(page.tab)」页导航标题未出现")
            attach(app, page.name)
        }
    }
}
