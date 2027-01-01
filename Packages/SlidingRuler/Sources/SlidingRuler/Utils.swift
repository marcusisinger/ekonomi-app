#if canImport(UIKit) || canImport(AppKit)
//
//  Utils.swift
//
//  SlidingRuler
//
//  MIT License
//
//  Copyright (c) 2020 Pierre Tacchi
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in all
//  copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
//  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
//  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
//  AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
//  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
//  OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
//  SOFTWARE.
//

import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

enum SlidingRulerPlatform {
    static var labelColor: Color {
        #if canImport(UIKit)
        return Color(uiColor: .label)
        #else
        return Color(nsColor: .labelColor)
        #endif
    }

    static var tertiaryLabelColor: Color {
        #if canImport(UIKit)
        return Color(uiColor: .tertiaryLabel)
        #else
        return Color(nsColor: .tertiaryLabelColor)
        #endif
    }

    static var screenScale: CGFloat {
        #if canImport(UIKit)
        return UIScreen.main.scale
        #else
        guard let scale = NSScreen.main?.backingScaleFactor else { return 1 }
        return scale
        #endif
    }
}

func NextLoop(_ perform: @escaping () -> ()) {
    DispatchQueue.main.async(execute: perform)
}

func withoutAnimation<Result>(_ body: () throws -> Result) rethrows -> Result {
    try withAnimation(nil, body)
}

#endif
