import Foundation
import DoomCore

public enum PanelGeometry {
    // Legacy Dimensions (UI_SPECIFICATION.md §3.1)
    public static let defaultWidth: CGFloat = 440.0
    public static let geminiWebWidth: CGFloat = 620.0
    public static let geminiWebHeight: CGFloat = 580.0
    public static let minHeight: CGFloat = 132.0
    public static let maxHeightCap: CGFloat = 560.0
    public static let screenHeightFraction: CGFloat = 0.70
    public static let screenMargin: CGFloat = 16.0

    // Phase 4.4 Unified Shared Workspace Dimensions
    public static let sharedDefaultWidth: CGFloat = 680.0
    public static let sharedDefaultHeight: CGFloat = 520.0
    public static let sharedMinWidth: CGFloat = 380.0
    public static let sharedMinHeight: CGFloat = 300.0

    public static var sharedDefaultSize: CGSize {
        CGSize(width: sharedDefaultWidth, height: sharedDefaultHeight)
    }

    public static var sharedMinSize: CGSize {
        CGSize(width: sharedMinWidth, height: sharedMinHeight)
    }

    // Compatibility dimensions pointing to unified workspace
    public static let doomDefaultWidth: CGFloat = sharedDefaultWidth
    public static let doomDefaultHeight: CGFloat = sharedDefaultHeight
    public static let doomMinWidth: CGFloat = sharedMinWidth
    public static let doomMinHeight: CGFloat = sharedMinHeight

    public static let geminiDefaultWidth: CGFloat = sharedDefaultWidth
    public static let geminiDefaultHeight: CGFloat = sharedDefaultHeight
    public static let geminiMinWidth: CGFloat = sharedMinWidth
    public static let geminiMinHeight: CGFloat = sharedMinHeight

    public static func defaultSize(for mode: PanelMode) -> CGSize {
        sharedDefaultSize
    }

    public static func minSize(for mode: PanelMode) -> CGSize {
        sharedMinSize
    }

    public static func clampedHeight(
        requested: CGFloat,
        screenVisibleHeight: CGFloat,
        maxCap: CGFloat = maxHeightCap
    ) -> CGFloat {
        let maxAllowed = min(maxCap, screenVisibleHeight * screenHeightFraction)
        let effectiveMax = max(minHeight, maxAllowed)
        return max(minHeight, min(requested, effectiveMax))
    }

    public static func frame(
        contentHeight: CGFloat,
        visibleFrame: CGRect,
        userOrigin: CGPoint? = nil,
        width: CGFloat = defaultWidth
    ) -> CGRect {
        let cap = (width == geminiWebWidth || width == geminiDefaultWidth || width == sharedDefaultWidth) ? max(maxHeightCap, max(geminiWebHeight, geminiDefaultHeight)) : maxHeightCap
        let height = clampedHeight(requested: contentHeight, screenVisibleHeight: visibleFrame.height, maxCap: cap)

        if let origin = userOrigin {
            let candidateRect = CGRect(origin: origin, size: CGSize(width: width, height: height))
            if visibleFrame.intersects(candidateRect) {
                let minX = visibleFrame.minX + screenMargin
                let maxX = max(minX, visibleFrame.maxX - width - screenMargin)
                let clampedX = min(max(origin.x, minX), maxX)

                let minY = visibleFrame.minY + screenMargin
                let maxY = max(minY, visibleFrame.maxY - height - screenMargin)
                let clampedY = min(max(origin.y, minY), maxY)

                return CGRect(x: clampedX, y: clampedY, width: width, height: height)
            }
        }

        // Default: top-right with 16 pt margins
        let x = visibleFrame.maxX - width - screenMargin
        let y = visibleFrame.maxY - height - screenMargin
        return CGRect(x: x, y: y, width: width, height: height)
    }

    /// Validates and clamps a candidate frame across all connected displays.
    /// Ensures panel is never lost off-screen and respects minimum mode dimensions.
    public static func validateAndClampFrame(
        candidate: CGRect,
        allScreens: [CGRect],
        defaultScreen: CGRect,
        minSize: CGSize
    ) -> CGRect {
        let effectiveWidth = max(candidate.width, minSize.width)
        let effectiveHeight = max(candidate.height, minSize.height)

        // Find intersecting screen
        let intersectingScreen = allScreens.first { $0.intersects(candidate) } ?? (defaultScreen.intersects(candidate) ? defaultScreen : nil)

        guard let targetScreen = intersectingScreen else {
            // Completely disconnected from any active screen: reposition to top-right of default screen
            let x = defaultScreen.maxX - effectiveWidth - screenMargin
            let y = defaultScreen.maxY - effectiveHeight - screenMargin
            return CGRect(x: max(defaultScreen.minX + screenMargin, x),
                          y: max(defaultScreen.minY + screenMargin, y),
                          width: min(effectiveWidth, targetVisibleDimension(defaultScreen.width)),
                          height: min(effectiveHeight, targetVisibleDimension(defaultScreen.height)))
        }

        let minX = targetScreen.minX + screenMargin
        let maxX = max(minX, targetScreen.maxX - effectiveWidth - screenMargin)
        let clampedX = min(max(candidate.origin.x, minX), maxX)

        let minY = targetScreen.minY + screenMargin
        let maxY = max(minY, targetScreen.maxY - effectiveHeight - screenMargin)
        let clampedY = min(max(candidate.origin.y, minY), maxY)

        return CGRect(
            x: clampedX,
            y: clampedY,
            width: min(effectiveWidth, targetVisibleDimension(targetScreen.width)),
            height: min(effectiveHeight, targetVisibleDimension(targetScreen.height))
        )
    }

    private static func targetVisibleDimension(_ total: CGFloat) -> CGFloat {
        max(100.0, total - (screenMargin * 2))
    }
}
