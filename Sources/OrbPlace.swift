import CoreGraphics
import Foundation

/// Where the orb sits, stored as a screen and an offset from one corner.
/// Kept free of AppKit so tests can restore a place after the display layout changes.
enum OrbPlace {
    enum Corner: String, Equatable {
        case bottomRight, bottomLeft, topRight, topLeft
    }

    struct Screen: Equatable {
        var id: String
        var visible: CGRect
    }

    struct Saved: Equatable {
        var screenID: String
        var corner: Corner
        var dx: CGFloat
        var dy: CGFloat
        var isCorner: Bool
    }

    struct Restored: Equatable {
        var frame: CGRect
        var isCorner: Bool
    }

    static let cornerGap: CGFloat = 24
    static let edgeInset: CGFloat = 8

    /// The usual first place: bottom right of the first screen, clear of the Dock.
    static func cornerFrame(on screen: Screen, ball: CGFloat) -> CGRect {
        CGRect(x: screen.visible.maxX - cornerGap - ball,
               y: screen.visible.minY + cornerGap,
               width: ball, height: ball)
    }

    /// Record the screen, the nearest corner, and how far the ball sits from that corner.
    static func save(ball: CGRect, screens: [Screen], isCorner: Bool) -> Saved? {
        guard let screen = containing(ball, in: screens) ?? screens.first else { return nil }
        if isCorner {
            return Saved(screenID: screen.id, corner: .bottomRight, dx: cornerGap, dy: cornerGap, isCorner: true)
        }
        let corner = nearestCorner(of: ball, on: screen.visible)
        let offset = offset(of: ball, from: corner, on: screen.visible)
        return Saved(screenID: screen.id, corner: corner, dx: offset.dx, dy: offset.dy, isCorner: false)
    }

    /// Put the ball back. If the saved screen is gone, fall back to the first screen's corner.
    static func restore(saved: Saved?, screens: [Screen], ball: CGFloat) -> Restored? {
        guard let home = screens.first else { return nil }
        guard let saved else {
            return Restored(frame: cornerFrame(on: home, ball: ball), isCorner: true)
        }
        guard let screen = screens.first(where: { $0.id == saved.screenID }) else {
            return Restored(frame: cornerFrame(on: home, ball: ball), isCorner: true)
        }
        if saved.isCorner {
            return Restored(frame: keepInside(cornerFrame(on: screen, ball: ball), on: screen.visible), isCorner: true)
        }
        let frame = frame(ball: ball, corner: saved.corner, dx: saved.dx, dy: saved.dy, on: screen.visible)
        return Restored(frame: keepInside(frame, on: screen.visible), isCorner: false)
    }

    static func keepInside(_ r: CGRect, on visible: CGRect) -> CGRect {
        let area = visible.insetBy(dx: edgeInset, dy: edgeInset)
        return CGRect(x: max(area.minX, min(r.minX, area.maxX - r.width)),
                      y: max(area.minY, min(r.minY, area.maxY - r.height)),
                      width: r.width, height: r.height)
    }

    static func containing(_ r: CGRect, in screens: [Screen]) -> Screen? {
        let mid = CGPoint(x: r.midX, y: r.midY)
        return screens.first { $0.visible.contains(mid) } ?? screens.first
    }

    static func nearestCorner(of ball: CGRect, on visible: CGRect) -> Corner {
        let candidates: [(Corner, CGPoint)] = [
            (.bottomRight, CGPoint(x: visible.maxX, y: visible.minY)),
            (.bottomLeft, CGPoint(x: visible.minX, y: visible.minY)),
            (.topRight, CGPoint(x: visible.maxX, y: visible.maxY)),
            (.topLeft, CGPoint(x: visible.minX, y: visible.maxY)),
        ]
        let ballCorner: (Corner) -> CGPoint = { corner in
            switch corner {
            case .bottomRight: return CGPoint(x: ball.maxX, y: ball.minY)
            case .bottomLeft: return CGPoint(x: ball.minX, y: ball.minY)
            case .topRight: return CGPoint(x: ball.maxX, y: ball.maxY)
            case .topLeft: return CGPoint(x: ball.minX, y: ball.maxY)
            }
        }
        return candidates.min { a, b in
            hypot(ballCorner(a.0).x - a.1.x, ballCorner(a.0).y - a.1.y)
                < hypot(ballCorner(b.0).x - b.1.x, ballCorner(b.0).y - b.1.y)
        }?.0 ?? .bottomRight
    }

    static func offset(of ball: CGRect, from corner: Corner, on visible: CGRect) -> (dx: CGFloat, dy: CGFloat) {
        switch corner {
        case .bottomRight: return (visible.maxX - ball.maxX, ball.minY - visible.minY)
        case .bottomLeft: return (ball.minX - visible.minX, ball.minY - visible.minY)
        case .topRight: return (visible.maxX - ball.maxX, visible.maxY - ball.maxY)
        case .topLeft: return (ball.minX - visible.minX, visible.maxY - ball.maxY)
        }
    }

    static func frame(ball: CGFloat, corner: Corner, dx: CGFloat, dy: CGFloat, on visible: CGRect) -> CGRect {
        switch corner {
        case .bottomRight:
            return CGRect(x: visible.maxX - dx - ball, y: visible.minY + dy, width: ball, height: ball)
        case .bottomLeft:
            return CGRect(x: visible.minX + dx, y: visible.minY + dy, width: ball, height: ball)
        case .topRight:
            return CGRect(x: visible.maxX - dx - ball, y: visible.maxY - dy - ball, width: ball, height: ball)
        case .topLeft:
            return CGRect(x: visible.minX + dx, y: visible.maxY - dy - ball, width: ball, height: ball)
        }
    }
}
