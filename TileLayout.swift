import SwiftUI

struct TileGeometry {
    var span: Int = 1   // сколько колонок занимает плашка
    var rows: Int = 1   // сколько «единиц» высоты
}

struct TileGeometryKey: LayoutValueKey {
    static let defaultValue = TileGeometry()
}

extension View {
    func tileGeometry(_ g: TileGeometry) -> some View {
        layoutValue(key: TileGeometryKey.self, value: g)
    }
}

/// Раскладка плашек с разной шириной/высотой. Плашки идут слева направо,
/// последняя плашка в строке растягивается на оставшиеся колонки, высота строки = самая высокая плашка.
struct TileFlowLayout: Layout {
    var columns: Int
    var spacing: CGFloat
    var unit: CGFloat

    private struct Row {
        var items: [Int]
        var spans: [Int]
    }

    private func buildRows(_ subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var cur = Row(items: [], spans: [])
        var used = 0
        for i in subviews.indices {
            let span = max(1, min(subviews[i][TileGeometryKey.self].span, columns))
            if used + span > columns, !cur.items.isEmpty {
                rows.append(finish(cur, used))
                cur = Row(items: [], spans: [])
                used = 0
            }
            cur.items.append(i)
            cur.spans.append(span)
            used += span
        }
        if !cur.items.isEmpty { rows.append(finish(cur, used)) }
        return rows
    }

    private func finish(_ row: Row, _ used: Int) -> Row {
        var r = row
        if used < columns, !r.spans.isEmpty {
            r.spans[r.spans.count - 1] += columns - used
        }
        return r
    }

    private func rowHeight(_ row: Row, _ subviews: Subviews) -> CGFloat {
        let maxRows = row.items.map { subviews[$0][TileGeometryKey.self].rows }.max() ?? 1
        return CGFloat(maxRows) * unit + CGFloat(maxRows - 1) * spacing
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 400
        let rows = buildRows(subviews)
        let total = rows.map { rowHeight($0, subviews) }.reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: w, height: total)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let colW = (bounds.width - spacing * CGFloat(columns - 1)) / CGFloat(columns)
        var y = bounds.minY
        for row in buildRows(subviews) {
            let h = rowHeight(row, subviews)
            var x = bounds.minX
            for (k, i) in row.items.enumerated() {
                let span = row.spans[k]
                let w = colW * CGFloat(span) + spacing * CGFloat(span - 1)
                subviews[i].place(at: CGPoint(x: x, y: y), anchor: .topLeading,
                                  proposal: ProposedViewSize(width: w, height: h))
                x += w + spacing
            }
            y += h + spacing
        }
    }
}
