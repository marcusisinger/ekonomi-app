#if canImport(UIKit) || canImport(AppKit)
//  VendoredShims.swift
//  salary
//
//  Small replacements for the two packages SlidingRuler depended on
//  (Pyroh/CoreGeometry and Pyroh/SmoothOperators), so the vendored copy
//  builds without any external package. Only the APIs actually used by the
//  ruler are provided.
//

import CoreGraphics

// MARK: - CoreGeometry replacements

extension CGSize {
    /// A zero-height size with the given width (used for 1-D offsets).
    init(horizontal: CGFloat) { self.init(width: horizontal, height: 0) }

    /// A size whose width and height are equal.
    init(square: CGFloat) { self.init(width: square, height: square) }

    /// Shorthand for `width`.
    var horizontal: CGFloat { width }

    static func + (lhs: CGSize, rhs: CGSize) -> CGSize {
        CGSize(width: lhs.width + rhs.width, height: lhs.height + rhs.height)
    }

    static func - (lhs: CGSize, rhs: CGSize) -> CGSize {
        CGSize(width: lhs.width - rhs.width, height: lhs.height - rhs.height)
    }
}

extension CGRect {
    /// A rect centered on a point with the given size.
    init(center: CGPoint, size: CGSize) {
        self.init(
            x: center.x - size.width / 2,
            y: center.y - size.height / 2,
            width: size.width,
            height: size.height
        )
    }

    /// A rect at the origin with the given size.
    init(size: CGSize) {
        self.init(origin: .zero, size: size)
    }

    /// The center of the rect.
    var center: CGPoint {
        CGPoint(x: midX, y: midY)
    }
}

extension CGPoint {
    /// Subtracts a translation from a point.
    static func - (lhs: CGPoint, rhs: CGPoint) -> CGPoint {
        CGPoint(x: lhs.x - rhs.x, y: lhs.y - rhs.y)
    }

    /// Subtracts a size (translation) from a point.
    static func - (lhs: CGPoint, rhs: CGSize) -> CGPoint {
        CGPoint(x: lhs.x - rhs.width, y: lhs.y - rhs.height)
    }
}

// MARK: - SmoothOperators replacements

extension CGFloat {
    /// Adds a scalar to the horizontal component of a size.
    static func + (lhs: CGFloat, rhs: CGSize) -> CGSize {
        CGSize(width: lhs + rhs.width, height: rhs.height)
    }
}

#endif
