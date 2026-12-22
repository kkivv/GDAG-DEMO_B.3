import JinnianCore
import SwiftUI
import WebKit

struct SchoolBrowser: View {
  let url: URL
  let session: Session
  @Environment(\.dismiss) private var dismiss
  @State private var problem = ""
  @State private var loading = true
  @State private var retry = 0
  var body: some View {
    NavigationStack {
      VStack(spacing: 0) {
        if loading { ProgressView().padding() }
        if !problem.isEmpty {
          RetryView(text: problem) {
            problem = ""
            loading = true
            retry += 1
          }.padding()
        }
        Page(url: url, session: session, problem: $problem, loading: $loading).id(retry)
      }
      .navigationTitle(url.host ?? "校园服务")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar { Button("关闭") { dismiss() } }
    }
  }
  private struct Page: UIViewRepresentable {
    let url: URL
    let session: Session
    @Binding var problem: String
    @Binding var loading: Bool
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> WKWebView {
      let config = WKWebViewConfiguration()
      config.websiteDataStore = session.webStore
      let view = WKWebView(frame: .zero, configuration: config)
      view.allowsBackForwardNavigationGestures = true
      view.navigationDelegate = context.coordinator
      if let ticket = session.takeTicket(for: url), !ticket.isEmpty {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "rz.jhc.cn"
        components.path = "/zfca/login"
        components.queryItems = [
          URLQueryItem(name: "iptoken", value: ticket),
          URLQueryItem(name: "service", value: "https://xuegong.jhc.cn/"),
        ]
        components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(
          of: "+", with: "%2B")
        if let login = components.url {
          context.coordinator.preparing = true
          var request = URLRequest(
            url: login, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
          request.setValue(ticket, forHTTPHeaderField: "iptoken")
          view.load(request)
          return view
        }
      }
      view.load(URLRequest(url: url))
      return view
    }
    func updateUIView(_ view: WKWebView, context: Context) {}
    static func dismantleUIView(_ view: WKWebView, coordinator: Coordinator) {
      view.stopLoading()
      view.navigationDelegate = nil
    }
    @MainActor final class Coordinator: NSObject, WKNavigationDelegate {
      let page: Page
      var preparing = false
      init(_ page: Page) { self.page = page }
      func webView(
        _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
      ) {
        guard let url = action.request.url, let host = url.host?.lowercased(),
          url.scheme == "https", url.user == nil, url.password == nil, (url.port ?? 443) == 443,
          host == "jhc.cn" || host.hasSuffix(".jhc.cn"),
          !preparing || ["rz.jhc.cn", "xuegong.jhc.cn"].contains(host)
        else {
          decisionHandler(.cancel)
          if action.targetFrame?.isMainFrame != false {
            page.loading = false
            page.problem = "已停止打开非校内或非 HTTPS 的页面。"
          }
          return
        }
        decisionHandler(.allow)
      }
      func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if preparing && webView.url?.host == "xuegong.jhc.cn" {
          preparing = false
          webView.load(URLRequest(url: page.url))
        } else {
          page.loading = false
        }
      }
      private func failed(_ error: Error) {
        if (error as NSError).code == NSURLErrorCancelled { return }
        page.loading = false
        page.problem = "网页未打开，请检查校园网络或重新登录。"
      }
      func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error)
      { failed(error) }
      func webView(
        _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
      ) { failed(error) }
    }
  }
}
