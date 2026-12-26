import SwiftUI

/// The tomato at any size. It's drawn that big, because enlarging the menu bar's 18-point image blurs it.
struct TomatoView: View {
    var body: some View {
        Canvas { context, size in
            var context = context
            context.scaleBy(x: size.width / 120, y: size.height / 120)
            TomatoArt.tomato(context)
        }
    }
}
