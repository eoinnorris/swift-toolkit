//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

// Platform types used by the parts of the navigator which also build on
// macOS: the preferences and the Readium CSS pipeline.

#if canImport(UIKit)
    import UIKit

    typealias UserInterfaceIdiom = UIUserInterfaceIdiom
    typealias PlatformEdgeInsets = UIEdgeInsets
    typealias PlatformFont = UIFont
    typealias PlatformFontDescriptor = UIFontDescriptor
    typealias PlatformColor = UIColor

#elseif canImport(AppKit)
    import AppKit

    /// Kind of device the navigator renders on. A Mac renders like an iPad.
    enum UserInterfaceIdiom {
        case unspecified, phone, pad, mac
    }

    typealias PlatformEdgeInsets = NSEdgeInsets
    typealias PlatformFont = NSFont
    typealias PlatformFontDescriptor = NSFontDescriptor
    typealias PlatformColor = NSColor

    extension NSEdgeInsets {
        static var zero: NSEdgeInsets { NSEdgeInsetsZero }
    }
#endif
