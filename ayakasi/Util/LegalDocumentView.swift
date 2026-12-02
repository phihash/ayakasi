import SwiftUI

enum LegalDocument {
    case privacy, terms

    var title: String {
        switch self {
        case .privacy: "プライバシーポリシー"
        case .terms: "利用規約"
        }
    }

    var urlString: String {
        switch self {
        case .privacy: AppConstants.privacyPolicyURL
        case .terms: AppConstants.termsOfServiceURL
        }
    }
}

struct LegalDocumentView: View {
    let document: LegalDocument
    @State private var lines: [String]?
    @State private var failed = false
    @State private var attempt = 0
    @ScaledMetric(relativeTo: .body) private var blankHeight: CGFloat = 16

    var body: some View {
        Group {
            if let lines {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(lines.indices, id: \.self) { index in
                            paragraph(lines[index])
                        }
                    }
                    .frame(maxWidth: 680, alignment: .leading)
                    .padding(20)
                    .frame(maxWidth: .infinity)
                    .textSelection(.enabled)
                }
            } else if failed {
                ContentUnavailableView {
                    Label("本文を読み込めませんでした", systemImage: "wifi.exclamationmark")
                } actions: {
                    Button("もう一度読み込む") { attempt += 1 }
                }
            } else {
                ProgressView("読み込み中…")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.appBackground)
        .foregroundStyle(Color.appTextPrimary)
        .navigationTitle(document.title)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: attempt) { await load() }
    }

    @ViewBuilder
    private func paragraph(_ line: String) -> some View {
        if line.isEmpty {
            Color.clear.frame(height: blankHeight).accessibilityHidden(true)
        } else if line.hasPrefix("## ") {
            Text(inline(line.dropFirst(3)))
                .appFont(.headline)
                .accessibilityAddTraits(.isHeader)
        } else if line.hasPrefix("- ") {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("•").accessibilityHidden(true)
                Text(inline(line.dropFirst(2)))
            }
            .appFont(.body)
        } else {
            Text(inline(line[...])).appFont(.body)
        }
    }

    private func inline(_ text: Substring) -> AttributedString {
        var result = AttributedString()
        var start = text.startIndex
        for match in text.matches(of: #/\*\*([^*\n]+)\*\*/#) {
            result += AttributedString(String(text[start..<match.range.lowerBound]))
            var bold = AttributedString(String(match.output.1))
            bold.inlinePresentationIntent = .stronglyEmphasized
            result += bold
            start = match.range.upperBound
        }
        result += AttributedString(String(text[start...]))
        return result
    }

    private func load() async {
        struct Payload: Decodable { let body: String }
        failed = false
        do {
            let url = try URL(document.urlString, strategy: .url)
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let body = try JSONDecoder().decode(Payload.self, from: data).body
            try Task.checkCancellation()
            lines = body.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
                .components(separatedBy: "\n")
        } catch {
            if !Task.isCancelled { failed = true }
        }
    }
}
