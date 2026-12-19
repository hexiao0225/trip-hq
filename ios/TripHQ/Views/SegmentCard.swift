import SwiftUI

struct SegmentCard: View {
    let segment: Segment
    let data: Snapshot

    var body: some View {
        let kind = data.kind(segment.kind), tint = Tint.of(segment.kind)
        HStack(alignment: .top, spacing: 12) {
            Text(kind.icon).font(.title3).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    chip(kind.label, tint.chip, tint.chipText)
                    if segment.cancelled { chip("Cancelled", Color(hex: 0xFEE2E2), Color(hex: 0xB91C1C)) }
                    ForEach(data.everyone.filter { segment.travelers.contains($0.id) }) { Badge(companion: $0) }
                }
                Text(segment.title).fontWeight(.medium).strikethrough(segment.cancelled)
                Group {
                    if let route = segment.route { Text(route) }
                    if let address = segment.address?.nonBlank { Text(address) }
                }.font(.subheadline).foregroundStyle(Color.muted)
                Text(segment.timing(kind)).font(.footnote.monospaced())
                if segment.vendor != nil || segment.confirmation != nil {
                    Text([segment.vendor, segment.confirmation].compactMap { $0 }.joined(separator: " · "))
                        .font(.footnote).foregroundStyle(Color.muted)
                }
            }
            Spacer(minLength: 0)
        }
        .multilineTextAlignment(.leading)
        .padding(14)
        .card(fill: tint.fill, border: tint.border)
        .opacity(segment.cancelled ? 0.6 : 1)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private func chip(_ text: String, _ fill: Color, _ color: Color) -> some View {
        Text(text.uppercased()).font(.caption2.weight(.semibold)).tracking(0.3)
            .padding(.horizontal, 6).padding(.vertical, 3)
            .foregroundStyle(color).background(fill, in: .rect(cornerRadius: 6))
    }
}
