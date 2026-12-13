import SwiftUI
import UIKit
import WebKit

@main
struct ApsuaTourApp: App {
    var body: some Scene {
        WindowGroup {
            TourBrowser()
        }
    }
}

private struct TourBrowser: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UINavigationController {
        let page = BrowserPage()
        let navigation = UINavigationController(rootViewController: page)
        navigation.setNavigationBarHidden(true, animated: false)
        page.openHome()
        return navigation
    }

    func updateUIViewController(_ controller: UINavigationController, context: Context) {}
}

private final class BrowserPage: UIViewController, WKNavigationDelegate, WKUIDelegate {
    private static let home = URL(string: "https://apsuatur.com/")!
    private let browser: WKWebView

    init(configuration: WKWebViewConfiguration = WKWebViewConfiguration()) {
        browser = WKWebView(frame: .zero, configuration: configuration)
        super.init(nibName: nil, bundle: nil)
        browser.navigationDelegate = self
        browser.uiDelegate = self
        browser.allowsBackForwardNavigationGestures = true
    }

    required init?(coder: NSCoder) { return nil }

    override func loadView() {
        view = browser
    }

    func openHome() {
        browser.load(URLRequest(url: Self.home))
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor action: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = action.request.url, let scheme = url.scheme?.lowercased() else {
            decisionHandler(.cancel)
            return
        }

        switch scheme {
        case "https", "http", "about", "blob", "data":
            decisionHandler(.allow)
        default:
            if action.sourceFrame.isMainFrame && action.navigationType == .linkActivated {
                UIApplication.shared.open(url) { [weak self] opened in
                    if !opened {
                        self?.showError("На iPhone нет приложения, которое может открыть эту ссылку.")
                    }
                }
            }
            decisionHandler(.cancel)
        }
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for action: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        guard action.targetFrame == nil,
              let scheme = action.request.url?.scheme?.lowercased(),
              ["https", "http", "about"].contains(scheme) else { return nil }

        let popup = BrowserPage(configuration: configuration)
        popup.navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "Закрыть", style: .done, target: popup, action: #selector(closePopup)
        )
        present(UINavigationController(rootViewController: popup), animated: true)
        return popup.browser
    }

    func webViewDidClose(_ webView: WKWebView) {
        closePopup()
    }

    @objc private func closePopup() {
        dismiss(animated: true)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        handleLoadError(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handleLoadError(error)
    }

    private func handleLoadError(_ error: Error) {
        let error = error as NSError
        guard error.domain != NSURLErrorDomain || error.code != NSURLErrorCancelled else { return }
        showError("Проверьте подключение к интернету и попробуйте ещё раз.", retry: true)
    }

    private func showError(_ message: String, retry: Bool = false) {
        guard presentedViewController == nil else { return }
        let alert = UIAlertController(title: "Апсуа Тур", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Закрыть", style: .cancel))
        if retry {
            alert.addAction(UIAlertAction(title: "Повторить", style: .default) { [weak self] _ in
                guard let self else { return }
                if self.browser.url == nil {
                    self.openHome()
                } else {
                    self.browser.reload()
                }
            })
        }
        present(alert, animated: true)
    }
}
