//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import Foundation
import os

/// Memory still available to this process, in bytes, or 0 when unknown.
///
/// Wraps `os_proc_available_memory()`, which is iOS-only. It returns 0 on the
/// iOS Simulator, and macOS has no per-process cap, so callers must treat 0 as
/// "no limit known".
package func availableProcessMemory() -> Int {
    #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        return os_proc_available_memory()
    #else
        return 0
    #endif
}
