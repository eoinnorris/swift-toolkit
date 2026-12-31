//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

#if canImport(UIKit)
    import UIKit

    /// Platform image type: `UIImage` on iOS, `NSImage` on macOS.
    public typealias ReadiumImage = UIImage

#elseif canImport(AppKit)
    import AppKit

    /// Platform image type: `UIImage` on iOS, `NSImage` on macOS.
    public typealias ReadiumImage = NSImage

    extension NSImage {
        /// Mirrors `UIImage(cgImage:)`, using the bitmap's pixel size.
        convenience init(cgImage: CGImage) {
            self.init(cgImage: cgImage, size: CGSize(width: cgImage.width, height: cgImage.height))
        }

        /// Mirrors `UIImage.pngData()`.
        func pngData() -> Data? {
            guard let cgImage = cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                return nil
            }
            return NSBitmapImageRep(cgImage: cgImage).representation(using: .png, properties: [:])
        }
    }
#endif
