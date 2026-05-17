import XCTest
import CoreGraphics
@testable import ForceGraph

final class ViewportTests: XCTestCase {
    func testRoundTripModelScreenModel() {
        var vp = Viewport()
        vp.scale = 2.5
        vp.translation = CGSize(width: 40, height: -15)

        let model = Vector2(12, -7)
        let screen = vp.toScreen(model)
        let back = vp.toModel(screen)
        XCTAssertEqual(back.x, model.x, accuracy: 1e-9)
        XCTAssertEqual(back.y, model.y, accuracy: 1e-9)
    }

    func testZoomAroundAnchorKeepsAnchorFixed() {
        var vp = Viewport()
        vp.viewSize = CGSize(width: 800, height: 600)
        vp.scale = 1
        let anchor = CGPoint(x: 300, y: 220)
        let modelUnderAnchorBefore = vp.toModel(anchor)

        vp.zoom(by: 1.8, around: anchor)

        let modelUnderAnchorAfter = vp.toModel(anchor)
        XCTAssertEqual(modelUnderAnchorBefore.x, modelUnderAnchorAfter.x, accuracy: 1e-9)
        XCTAssertEqual(modelUnderAnchorBefore.y, modelUnderAnchorAfter.y, accuracy: 1e-9)
        XCTAssertEqual(vp.scale, 1.8, accuracy: 1e-9)
    }

    func testZoomClampsToRange() {
        var vp = Viewport()
        vp.viewSize = CGSize(width: 800, height: 600)
        vp.zoom(by: 1000, around: .zero)
        XCTAssertEqual(vp.scale, Viewport.zoomRange.upperBound)
        vp.zoom(by: 0.00001, around: .zero)
        XCTAssertEqual(vp.scale, Viewport.zoomRange.lowerBound)
    }

    func testReadableScaleKeepsLabelsVisible() {
        // We never fit the whole graph; we open at a readable scale that must
        // be above the label-drop LOD threshold.
        var vp = Viewport()
        vp.scale = Viewport.readableScale
        XCTAssertGreaterThan(Viewport.readableScale, Viewport.labelDropScale)
        XCTAssertTrue(vp.labelsVisible)
    }

    func testCenterOnPlacesPointAtViewportCenter() {
        var vp = Viewport()
        vp.viewSize = CGSize(width: 640, height: 480)
        vp.scale = 1.5
        let p = Vector2(123, -45)
        vp.center(on: p)
        let screen = vp.toScreen(p)
        XCTAssertEqual(screen.x, 320, accuracy: 1e-9)
        XCTAssertEqual(screen.y, 240, accuracy: 1e-9)
    }

    func testPanTranslates() {
        var vp = Viewport()
        vp.translation = CGSize(width: 10, height: 20)
        vp.pan(by: CGSize(width: 5, height: -7))
        XCTAssertEqual(vp.translation.width, 15)
        XCTAssertEqual(vp.translation.height, 13)
    }

    func testLabelVisibilityTracksLODThreshold() {
        var vp = Viewport()
        vp.scale = Viewport.labelDropScale - 0.01
        XCTAssertFalse(vp.labelsVisible)
        vp.scale = Viewport.labelDropScale + 0.01
        XCTAssertTrue(vp.labelsVisible)
    }

    func testSeededLayoutIsDeterministic() {
        let nodes = (0..<50).map { GraphNode<Void>(id: "n\($0)", label: "n\($0)") }
        let graph = Graph(nodes: nodes, edges: [])
        let a = SeededLayout.positions(for: graph, seed: 7)
        let b = SeededLayout.positions(for: graph, seed: 7)
        XCTAssertEqual(a, b, "same (graph, seed) ⇒ identical layout")

        let c = SeededLayout.positions(for: graph, seed: 8)
        XCTAssertNotEqual(a, c, "different seed ⇒ different layout")
        XCTAssertEqual(a.count, 50)
        XCTAssertEqual(a[0], .zero, "first node sits at the spiral origin")
    }
}
