import DevKitCore
import SwiftUI

struct ResultReportView: View {
  let report: ResultReport
  private var tint: Color { report.state == "success" ? .green : ["difference", "warning"].contains(report.state) ? .orange : .red }
  private var symbol: String { report.state == "success" ? "checkmark.seal.fill" : report.state == "difference" ? "plusminus.circle.fill" : "exclamationmark.circle.fill" }
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .top, spacing: 10) {
        Image(systemName: symbol).font(.system(size: 16)).foregroundStyle(tint)
          .frame(width: 30, height: 30).background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        VStack(alignment: .leading, spacing: 2) {
          Text(report.title).font(.system(size: 13, weight: .semibold))
          Text(report.detail).font(.system(size: 11.5)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading)
      }
      if !report.metrics.isEmpty {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 8) { metrics }
          LazyVGrid(columns: [GridItem(.adaptive(minimum: 96))], alignment: .leading, spacing: 6) { metrics }
        }
      }
    }.padding(.horizontal, 16).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading)
      .background(tint.opacity(0.05)).textSelection(.enabled)
      .overlay(alignment: .bottom) { Divider().opacity(0.55) }
  }
  private var metrics: some View {
    ForEach(Array(report.metrics.enumerated()), id: \.offset) { _, metric in
      VStack(alignment: .leading, spacing: 2) {
        Text(metric.value).font(.system(size: 14, weight: .semibold, design: .rounded)).monospacedDigit()
        Text(metric.label).font(.system(size: 10.5)).foregroundStyle(.secondary)
      }.frame(minWidth: 64, maxWidth: .infinity, alignment: .leading).padding(.horizontal, 10).padding(.vertical, 7)
        .background(Color(nsColor: .workspaceCard).opacity(0.75), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay {
          RoundedRectangle(cornerRadius: 7, style: .continuous)
            .strokeBorder(.primary.opacity(0.07), lineWidth: 0.5)
        }
    }
  }
}
