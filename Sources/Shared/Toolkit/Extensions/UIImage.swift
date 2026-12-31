//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import func AVFoundation.AVMakeRect
import CoreGraphics
import Foundation
#if canImport(UIKit)
    import UIKit
#else
    import AppKit
#endif

extension ReadiumImage {
    /// Creates a `UIImage` by rendering an SVG document from the given data,
    /// scaled down to fit `maxSize` pixels with `scale = 1` while preserving
    /// the aspect ratio.
    ///
    /// If the SVG canvas is smaller than `maxSize`, it is rendered at its
    /// native size to avoid upscaling embedded bitmaps.
    ///
    /// Returns `nil` if the data is not a valid SVG or if SVG rendering is
    /// unavailable on the current platform.
    static func fromSVG(_ data: Data, maxSize: CGSize) -> ReadiumImage? {
        guard
            let createFromData = CoreSVG.createFromData,
            let getCanvasSize = CoreSVG.getCanvasSize,
            let drawInContext = CoreSVG.drawInContext,
            let releaseDocument = CoreSVG.releaseDocument,
            let document = createFromData(data as CFData, nil)
        else {
            return nil
        }
        let svgDocument = document.takeUnretainedValue()
        defer { releaseDocument(svgDocument) }

        let canvasSize = getCanvasSize(svgDocument)
        guard canvasSize.width > 0, canvasSize.height > 0 else {
            return nil
        }

        // Render at the smaller of the canvas size and the requested max
        // size, preserving the SVG aspect ratio.
        let renderSize: CGSize
        if canvasSize.width <= maxSize.width, canvasSize.height <= maxSize.height {
            renderSize = canvasSize
        } else {
            let targetRect = AVMakeRect(
                aspectRatio: canvasSize,
                insideRect: CGRect(origin: .zero, size: maxSize)
            )
            renderSize = targetRect.size
        }

        let scaleX = renderSize.width / canvasSize.width
        let scaleY = renderSize.height / canvasSize.height
        #if canImport(UIKit)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let renderer = UIGraphicsImageRenderer(size: renderSize, format: format)
            return renderer.image { ctx in
                let cgContext = ctx.cgContext
                cgContext.translateBy(x: 0, y: renderSize.height)
                cgContext.scaleBy(x: scaleX, y: -scaleY)
                drawInContext(cgContext, svgDocument)
            }
        #else
            // CoreGraphics bitmap contexts are already bottom-left origin, so
            // only the scale is applied.
            return renderBitmap(size: renderSize) { cgContext in
                cgContext.scaleBy(x: scaleX, y: scaleY)
                drawInContext(cgContext, svgDocument)
            }
        #endif
    }

    /// Returns the image scaled down to fit within `maxSize` pixels, preserving
    /// the aspect ratio without upscaling.
    ///
    /// The returned image always has `scale = 1`.
    func scaleToFit(maxSize: CGSize) -> ReadiumImage {
        #if canImport(UIKit)
            let scale = scale
        #else
            // NSImage has no scale: use the pixel size of its best bitmap.
            let scale = representations
                .map { size.width > 0 ? CGFloat($0.pixelsWide) / size.width : 1 }
                .max() ?? 1
        #endif
        let pixelSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderSize: CGSize
        if pixelSize.width <= maxSize.width, pixelSize.height <= maxSize.height {
            if scale == 1 {
                return self
            }
            renderSize = pixelSize
        } else {
            renderSize = AVMakeRect(aspectRatio: pixelSize, insideRect: CGRect(origin: .zero, size: maxSize)).size
        }

        #if canImport(UIKit)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let renderer = UIGraphicsImageRenderer(size: renderSize, format: format)
            return renderer.image { _ in
                draw(in: CGRect(origin: .zero, size: renderSize))
            }
        #else
            guard let cgImage = cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                return self
            }
            return Self.renderBitmap(size: renderSize) { cgContext in
                cgContext.interpolationQuality = .high
                cgContext.draw(cgImage, in: CGRect(origin: .zero, size: renderSize))
            } ?? self
        #endif
    }

    #if !canImport(UIKit)
        /// Renders into an sRGB bitmap of `size` pixels (bottom-left origin).
        private static func renderBitmap(size: CGSize, draw: (CGContext) -> Void) -> NSImage? {
            let width = max(1, Int(size.width.rounded()))
            let height = max(1, Int(size.height.rounded()))
            guard let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                return nil
            }
            draw(context)
            return context.makeImage().map { NSImage(cgImage: $0) }
        }
    #endif
}

private enum CoreSVG {
    typealias CreateFromData = @convention(c) (CFData, CFDictionary?) -> Unmanaged<CFTypeRef>?
    typealias GetCanvasSize = @convention(c) (CFTypeRef) -> CGSize
    typealias DrawInContext = @convention(c) (CGContext, CFTypeRef) -> Void
    typealias ReleaseDocument = @convention(c) (CFTypeRef) -> Void

    static let createFromData: CreateFromData? = load("CGSVGDocumentCreateFromData")
    static let getCanvasSize: GetCanvasSize? = load("CGSVGDocumentGetCanvasSize")
    static let drawInContext: DrawInContext? = load("CGContextDrawSVGDocument")
    static let releaseDocument: ReleaseDocument? = load("CGSVGDocumentRelease")

    private static func load<T>(_ name: String) -> T? {
        guard let sym = dlsym(dlopen(nil, RTLD_LAZY), name) else { return nil }
        return unsafeBitCast(sym, to: T.self)
    }
}
