// SwiftUI — same card (NOT compiled here: no Xcode in the Linux container)
import SwiftUI
struct ProductCard: View {
    let name: String, brand: String, price: String, stock: String
    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0xC9C2B6)).frame(width: 72, height: 72)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.custom("Heebo", size: 16).weight(.bold))
                Text("\(brand) · \(stock)").font(.custom("Heebo", size: 13)).foregroundStyle(Color(hex: 0x6E655B))
                Text(price).font(.custom("Heebo", size: 18).weight(.heavy)).monospacedDigit()
            }
            Spacer()
            Button { } label: { Image(systemName: "plus").foregroundStyle(.white).frame(width: 44, height: 44) }
                .background(Color(hex: 0xF26B1D), in: RoundedRectangle(cornerRadius: 12))
                .accessibilityLabel("הוסף לסל")
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 20).stroke(Color(hex: 0xE9E2D9)))
        .environment(\.layoutDirection, .rightToLeft)
    }
}
extension Color { init(hex: UInt) { self.init(red: Double((hex >> 16) & 0xFF)/255, green: Double((hex >> 8) & 0xFF)/255, blue: Double(hex & 0xFF)/255) } }
