//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import CoreGraphics
import Foundation
import ReadiumShared
#if canImport(UIKit)
    import UIKit
#endif

/// Applies `EPUBPreferences` to the reflowable HTML resources of a
/// publication with Readium CSS, for apps which render the EPUB in their own
/// web view rather than in `EPUBNavigatorViewController`, for example on
/// macOS.
///
/// It resolves the `EPUBSettings` the same way as the navigator: preference
/// first, then the publication metadata, then the `defaults`.
///
/// The app serves the Readium CSS stylesheets of ``assetsDirectory`` at the
/// `assetsBaseURL` given to the initializer, then passes each HTML resource
/// through ``style(_:at:)`` before handing it to its web view.
public struct EPUBStyler: Sendable {
    /// Folder of the static assets of the navigator, holding the Readium CSS
    /// stylesheets in its `readium-css` subfolder. Serve it at the
    /// `assetsBaseURL` of the styler.
    public static var assetsDirectory: URL {
        Bundle.module.resourceURL!.appendingPathComponent("Assets/Static", isDirectory: true)
    }

    /// Settings resolved from the last submitted preferences.
    public private(set) var settings: EPUBSettings

    /// Preferences last submitted.
    public private(set) var preferences: EPUBPreferences

    private let publication: Publication
    private let defaults: EPUBDefaults
    private let layouts: EPUBLayouts
    private let userInterfaceIdiom: UserInterfaceIdiom
    private var viewportSize: CGSize?
    private var css: ReadiumCSS
    private let characterWidthResolver: CharacterWidthResolver

    /// - Parameters:
    ///   - assetsBaseURL: URL at which the app serves ``assetsDirectory``.
    ///   - viewportSize: Size of the web view, used to resolve the line
    ///     length and the number of columns. Update it with
    ///     ``setViewportSize(_:)``.
    public init(
        publication: Publication,
        preferences: EPUBPreferences = EPUBPreferences(),
        defaults: EPUBDefaults = EPUBDefaults(),
        assetsBaseURL: any AbsoluteURL,
        viewportSize: CGSize? = nil
    ) {
        self.publication = publication
        self.preferences = preferences
        self.defaults = defaults
        self.viewportSize = viewportSize
        layouts = EPUBLayouts(readingOrder: publication.readingOrder, metadata: publication.metadata)
        #if os(iOS)
            userInterfaceIdiom = .pad
        #else
            userInterfaceIdiom = .mac
        #endif
        characterWidthResolver = CharacterWidthResolver(fontFamilyDeclarations: [])
        settings = EPUBSettings(
            preferences: preferences,
            defaults: defaults,
            metadata: publication.metadata,
            layouts: layouts,
            userInterfaceIdiom: userInterfaceIdiom
        )
        css = ReadiumCSS(
            layout: CSSLayout(),
            baseURL: assetsBaseURL.appendingPath("readium-css", isDirectory: true),
            isEBPAJ: publication.metadata.isEBPAJ
        )
        updateCSS()
    }

    /// Returns the settings that `preferences` would produce, without
    /// applying them.
    public func settings(for preferences: EPUBPreferences) -> EPUBSettings {
        EPUBSettings(
            preferences: preferences,
            defaults: defaults,
            metadata: publication.metadata,
            layouts: layouts,
            userInterfaceIdiom: userInterfaceIdiom
        )
    }

    /// Applies new preferences. Resources styled afterwards follow them; to
    /// update a resource already displayed, apply ``cssProperties`` to its
    /// `html` element, or reload it.
    public mutating func submitPreferences(_ preferences: EPUBPreferences) {
        self.preferences = preferences
        settings = settings(for: preferences)
        updateCSS()
    }

    /// Updates the size of the web view, which the line length and the
    /// number of columns depend on.
    public mutating func setViewportSize(_ size: CGSize?) {
        guard size != viewportSize else { return }
        viewportSize = size
        updateCSS()
    }

    /// Readium CSS properties (`--USER__*`, `--RS__*`) of the current
    /// settings, to set on the `html` element of a displayed resource. A
    /// `nil` value removes the property.
    public var cssProperties: [String: String?] {
        var properties: [String: String?] = [:]
        for (k, v) in css.rsProperties.cssProperties() {
            properties[k] = v
        }
        for (k, v) in css.userProperties.cssProperties() {
            properties[k] = v
        }
        return properties
    }

    /// Whether the resource at `href` is reflowable HTML, which Readium CSS
    /// styles.
    public func isStyled<HREF: URLConvertible>(_ href: HREF) -> Bool {
        guard let link = publication.linkWithHREF(href) else { return false }
        return link.mediaType?.isHTML == true
            && publication.metadata.epubLayout(of: link) == .reflowable
    }

    /// Injects Readium CSS in the HTML resource at `href`, when it is
    /// reflowable. Other resources are returned unchanged.
    public func style<HREF: URLConvertible>(_ resource: Resource, at href: HREF) -> Resource {
        guard isStyled(href) else {
            return resource
        }
        let css = css
        return resource.mapAsString { content in
            (try? css.inject(in: content)) ?? content
        }
    }

    /// Injects Readium CSS in reflowable HTML content.
    public func style(html: String) throws -> String {
        try css.inject(in: html)
    }

    private mutating func updateCSS() {
        let settings = settings
        let layout = viewportSize.flatMap { size -> LayoutResolver.Layout? in
            guard size.width > 0, size.height > 0 else { return nil }
            let characterWidth = characterWidthResolver.characterWidth(
                in: CharacterWidthResolver.Font(
                    family: settings.fontFamily,
                    fontWeight: settings.fontWeight,
                    fontWidth: settings.fontWidth,
                    fontSize: settings.fontSize
                ),
                letterSpacing: settings.isApplicable(\.letterSpacing) ? settings.letterSpacing : nil,
                bodyZoom: ReadiumCSS.bodyZoom(fontSize: settings.fontSize, userInterfaceIdiom: userInterfaceIdiom),
                isCJK: settings.cssLayout.stylesheets.isCJK
            )
            return LayoutResolver().layout(
                settings: settings,
                characterWidth: characterWidth,
                viewportSize: size
            )
        }
        css.update(with: settings, userInterfaceIdiom: userInterfaceIdiom, resolvedLayout: layout)
    }
}
