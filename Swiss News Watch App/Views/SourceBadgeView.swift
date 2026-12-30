import SwiftUI

/// A source's logo. Wide and square logos get the same width, so the names
/// next to them line up.
struct SourceBadgeView: View {
    let sourceId: String
    var size: CGFloat = 24

    var body: some View {
        if let source = NewsSource.byId[sourceId] {
            Image(source.logoName)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.2))
                .accessibilityHidden(true)
        }
    }
}
