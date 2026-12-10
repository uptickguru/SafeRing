import SwiftUI
import UIKit

/// Wallet-sized printable card: what HumanAnswer watches + how to enable.
/// Print via system printer dialog or Share → Print.
struct PrintableProtectionCardView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    cardPreview
                        .padding(.horizontal)

                    Text("Prints as a small 3×5 style card. Use Print, or Share to PDF.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)

                    Button {
                        ProtectionCardPrinter.print()
                    } label: {
                        Label("Print card", systemImage: "printer.fill")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(red: 0.16, green: 0.15, blue: 0.14))
                    .padding(.horizontal)

                    Button {
                        ProtectionCardPrinter.sharePDF()
                    } label: {
                        Label("Share PDF", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.bordered)
                    .padding(.horizontal)
                }
                .padding(.vertical, 20)
            }
            .background(Color(red: 0.97, green: 0.965, blue: 0.955))
            .navigationTitle("Printable card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    /// On-screen preview (mirrors print layout).
    private var cardPreview: some View {
        ProtectionCardContent()
            .padding(16)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(red: 0.97, green: 0.965, blue: 0.955))
                    .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color(red: 0.62, green: 0.52, blue: 0.34).opacity(0.45), lineWidth: 1)
            )
    }
}

/// Shared card body — used for preview + print renderer.
struct ProtectionCardContent: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("HumanAnswer")
                    .font(.system(size: 13, weight: .semibold, design: .default))
                    .tracking(2)
                    .foregroundStyle(Color(red: 0.62, green: 0.52, blue: 0.34))
                Spacer()
                Text("Family protection")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }

            Rectangle()
                .fill(Color(red: 0.62, green: 0.52, blue: 0.34).opacity(0.35))
                .frame(height: 1)

            Text("What this phone watches")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color(red: 0.16, green: 0.15, blue: 0.14))

            VStack(alignment: .leading, spacing: 6) {
                bullet("Unknown SMS → Junk when filter is ON")
                bullet("Scam keywords in texts (gift cards, IRS, wire…)")
                bullet("Call labels / blocks from your Shield list")
                bullet("SMS/Call Reporting when you tap Report")
                bullet("After a long call → quick “Are you OK?” check-in")
                bullet("iOS cannot listen to live cellular calls — use Call Blocking + junk filter + HELP")
            }

            Text("What it does not do")
                .font(.system(size: 13, weight: .semibold))
                .padding(.top, 4)
            VStack(alignment: .leading, spacing: 4) {
                bullet("Replace the Phone app mid-ring")
                bullet("Read every text into a cloud inbox by default")
                bullet("Hear private cellular audio without Protect / bridge")
            }
            .font(.system(size: 11))
            .foregroundStyle(.secondary)

            Rectangle()
                .fill(Color.black.opacity(0.08))
                .frame(height: 1)
                .padding(.vertical, 2)

            Text("Turn on (once)")
                .font(.system(size: 13, weight: .semibold))

            VStack(alignment: .leading, spacing: 4) {
                step("1", "Settings → Apps → Messages → Unknown & Spam → Filter ON → HumanAnswer")
                step("2", "Settings → Phone → Call Blocking → HumanAnswer ON")
                step("3", "Settings → Phone → SMS/Call Reporting → HumanAnswer")
                step("4", "Open HumanAnswer once after each update")
            }

            HStack {
                Text("kevinasbury.com")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("More Babies More Laughs · quietly")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 4)
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•")
                .foregroundStyle(Color(red: 0.48, green: 0.22, blue: 0.24))
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(Color(red: 0.16, green: 0.15, blue: 0.14))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func step(_ n: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(n)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(Color(red: 0.62, green: 0.52, blue: 0.34))
                .frame(width: 14, alignment: .leading)
            Text(text)
                .font(.system(size: 11))
                .foregroundStyle(Color(red: 0.16, green: 0.15, blue: 0.14))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

enum ProtectionCardPrinter {
    /// ~3×5 in at 72 dpi points (print can scale).
    private static let cardSize = CGSize(width: 360, height: 540)

    @MainActor
    static func renderImage() -> UIImage {
        let view = ProtectionCardContent()
            .padding(20)
            .frame(width: cardSize.width, height: cardSize.height, alignment: .topLeading)
            .background(Color(red: 0.97, green: 0.965, blue: 0.955))
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        return renderer.uiImage ?? UIImage()
    }

    @MainActor
    static func renderPDF() -> Data {
        let view = ProtectionCardContent()
            .padding(24)
            .frame(width: cardSize.width, height: cardSize.height, alignment: .topLeading)
            .background(Color(red: 0.97, green: 0.965, blue: 0.955))
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("HumanAnswer-protection-card.pdf")
        renderer.render { size, renderInContext in
            var box = CGRect(origin: .zero, size: cardSize)
            guard let pdf = CGContext(consumer: CGDataConsumer(url: url as CFURL)!, mediaBox: &box, nil) else { return }
            pdf.beginPage(mediaBox: &box)
            renderInContext(pdf)
            pdf.endPage()
            pdf.closePDF()
        }
        // ImageRenderer PDF API (iOS 16+)
        var pdfData = Data()
        renderer.render { size, ctx in
            // fallback empty
        }
        if let data = try? Data(contentsOf: url), !data.isEmpty {
            return data
        }
        // UIGraphics PDF fallback
        let page = CGRect(origin: .zero, size: cardSize)
        let format = UIGraphicsPDFRendererFormat()
        let pdfRenderer = UIGraphicsPDFRenderer(bounds: page, format: format)
        let img = renderImage()
        return pdfRenderer.pdfData { c in
            c.beginPage()
            img.draw(in: page.insetBy(dx: 0, dy: 0))
        }
    }

    @MainActor
    static func print() {
        let img = renderImage()
        let printVC = UIPrintInteractionController.shared
        let info = UIPrintInfo.printInfo()
        info.outputType = .general
        info.jobName = "HumanAnswer protection card"
        info.orientation = .portrait
        printVC.printInfo = info
        printVC.printingItem = img
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.keyWindow?.rootViewController ?? scene.windows.first?.rootViewController else {
            printVC.present(animated: true)
            return
        }
        var presenter = root
        while let presented = presenter.presentedViewController { presenter = presented }
        printVC.present(from: presenter.view.bounds, in: presenter.view, animated: true, completionHandler: nil)
    }

    @MainActor
    static func sharePDF() {
        let data = renderPDF()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("HumanAnswer-card.pdf")
        try? data.write(to: url)
        let ac = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.keyWindow?.rootViewController ?? scene.windows.first?.rootViewController else { return }
        var presenter = root
        while let presented = presenter.presentedViewController { presenter = presented }
        if let pop = ac.popoverPresentationController {
            pop.sourceView = presenter.view
            pop.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 1, height: 1)
        }
        presenter.present(ac, animated: true)
    }
}

#Preview {
    PrintableProtectionCardView()
}
