import UIKit
import WebKit
import Network
import StoreKit
import AVKit
import CoreSpotlight
import UserNotifications

class ViewController: UIViewController, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler, UIScrollViewDelegate, UIDocumentPickerDelegate, UISearchBarDelegate {

    // MARK: - Properties
    private var webView: WKWebView!
    private var progressBar: UIProgressView!
    private var refreshControl: UIRefreshControl!
    private var offlineView: UIView?
    private var progressObservation: NSKeyValueObservation?
    private var titleObservation: NSKeyValueObservation?

    private let baseURL = "https://movix.rodeo/?redirect"
    private let allowedHost = "movix.rodeo"
    private var isOffline = false
    private var lastBackSwipeTime: TimeInterval = 0

    // File upload
    private var fileUploadCompletion: (([URL]) -> Void)?

    // Fullscreen video
    private var fullscreenView: UIView?
    private var fullscreenDismissBlock: (() -> Void)?

    // Network monitor
    private var networkMonitor: NWPathMonitor?

    // PiP controller
    private var pipController: AVPictureInPictureController?
    // Search bar
    private var searchBar: UISearchBar?
    private var searchBarVisible = false
    

    // MARK: - Status Bar
    override var preferredStatusBarStyle: UIStatusBarStyle {
        let brightness = colorBrightness(UIColor(red: 0.545, green: 0.361, blue: 0.965, alpha: 1.0))
        return brightness > 0.7 ? .darkContent : .lightContent
    }

    override var prefersStatusBarHidden: Bool {
        return fullscreenView != nil
    }

    // MARK: - Lifecycle
    
    

    override func viewDidLoad() {
        
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 1.000, green: 1.000, blue: 1.000, alpha: 1.0)

        setupWebView()
        setupProgressBar()
        setupRefreshControl()
        setupNetworkMonitor()
        setupDeepLinkObserver()
        setupQuickActionObserver()
        setupSwipeNavigation()
        setupSearchBar()
        setupKeyboardAvoidance()
        setupBottomTabs()
        setupDynamicTypeObserver()
        applyDarkModeToWebView()

        // License check (subscription enforcement)
        LicenseChecker.shared.check(from: self) { _ in }

        // AdMob ads (remote config)
        

        loadURL(baseURL)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        setNeedsStatusBarAppearanceUpdate()
    }

    deinit {
        progressObservation?.invalidate()
        titleObservation?.invalidate()
        NotificationCenter.default.removeObserver(self)
        networkMonitor?.cancel()
        
    }

    // MARK: - Dynamic Type Support
    private func setupDynamicTypeObserver() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(contentSizeCategoryDidChange),
            name: UIContentSizeCategory.didChangeNotification,
            object: nil
        )
    }

    @objc private func contentSizeCategoryDidChange() {
        let category = UIApplication.shared.preferredContentSizeCategory
        let scale: CGFloat
        switch category {
        case .extraSmall: scale = 0.8
        case .small: scale = 0.85
        case .medium: scale = 0.9
        case .large: scale = 1.0
        case .extraLarge: scale = 1.1
        case .extraExtraLarge: scale = 1.2
        case .extraExtraExtraLarge: scale = 1.3
        case .accessibilityMedium: scale = 1.4
        case .accessibilityLarge: scale = 1.6
        case .accessibilityExtraLarge: scale = 1.8
        case .accessibilityExtraExtraLarge: scale = 2.0
        case .accessibilityExtraExtraExtraLarge: scale = 2.2
        default: scale = 1.0
        }

        let css = """
        var dtStyle = document.getElementById('myweb2app-dynamic-type');
        if (!dtStyle) {
            dtStyle = document.createElement('style');
            dtStyle.id = 'myweb2app-dynamic-type';
            document.head.appendChild(dtStyle);
        }
        dtStyle.textContent = 'html { font-size: \(scale * 100)% !important; }';
        """
        webView.evaluateJavaScript(css, completionHandler: nil)
    }

    // MARK: - Dark Mode Support
    private func applyDarkModeToWebView() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        webView?.evaluateJavaScript(
            "document.documentElement.setAttribute('data-theme', '\(isDark ? "dark" : "light")')",
            completionHandler: nil
        )
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.userInterfaceStyle != previousTraitCollection?.userInterfaceStyle {
            applyDarkModeToWebView()
            // Notify JS
            let isDark = traitCollection.userInterfaceStyle == .dark
            webView.evaluateJavaScript(
                "if (window.My Web2App && window.My Web2App.onThemeChange) { window.My Web2App.onThemeChange('\(isDark ? "dark" : "light")'); }",
                completionHandler: nil
            )
        }
    }

    // MARK: - Keyboard Avoidance
    private func setupKeyboardAvoidance() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardWillShow(_:)),
            name: UIResponder.keyboardWillShowNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardWillHide(_:)),
            name: UIResponder.keyboardWillHideNotification,
            object: nil
        )
    }

    @objc private func keyboardWillShow(_ notification: Notification) {
        guard let keyboardFrame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect,
              let duration = notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double else { return }

        let keyboardHeight = keyboardFrame.height
        UIView.animate(withDuration: duration) {
            self.webView.scrollView.contentInset.bottom = keyboardHeight
            self.webView.scrollView.verticalScrollIndicatorInsets.bottom = keyboardHeight
        }

        // Scroll to focused element
        webView.evaluateJavaScript("""
            (function() {
                var el = document.activeElement;
                if (el && (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA' || el.isContentEditable)) {
                    el.scrollIntoView({ behavior: 'smooth', block: 'center' });
                }
            })();
        """, completionHandler: nil)
    }

    @objc private func keyboardWillHide(_ notification: Notification) {
        guard let duration = notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double else { return }
        UIView.animate(withDuration: duration) {
            self.webView.scrollView.contentInset.bottom = 0
            self.webView.scrollView.verticalScrollIndicatorInsets.bottom = 0
        }
    }


    // MARK: - Search Bar
    private func setupSearchBar() {
        let bar = UISearchBar()
        bar.delegate = self
        bar.placeholder = "Rechercher..."
        bar.searchBarStyle = .minimal
        bar.translatesAutoresizingMaskIntoConstraints = false
        bar.isHidden = true
        bar.barTintColor = UIColor(red: 0.545, green: 0.361, blue: 0.965, alpha: 1.0)
        bar.tintColor = UIColor(red: 0.545, green: 0.361, blue: 0.965, alpha: 1.0)
        view.addSubview(bar)

        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bar.heightAnchor.constraint(equalToConstant: 56)
        ])
        self.searchBar = bar

        // Add search button as a floating button
        let searchButton = UIButton(type: .system)
        searchButton.setImage(UIImage(systemName: "magnifyingglass"), for: .normal)
        searchButton.tintColor = .white
        searchButton.backgroundColor = UIColor(red: 0.545, green: 0.361, blue: 0.965, alpha: 1.0)
        searchButton.layer.cornerRadius = 22
        searchButton.layer.shadowColor = UIColor.black.cgColor
        searchButton.layer.shadowOffset = CGSize(width: 0, height: 2)
        searchButton.layer.shadowRadius = 4
        searchButton.layer.shadowOpacity = 0.3
        searchButton.translatesAutoresizingMaskIntoConstraints = false
        searchButton.addTarget(self, action: #selector(toggleSearchBar), for: .touchUpInside)
        searchButton.tag = 8888
        view.addSubview(searchButton)

        NSLayoutConstraint.activate([
            searchButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            searchButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            searchButton.widthAnchor.constraint(equalToConstant: 44),
            searchButton.heightAnchor.constraint(equalToConstant: 44)
        ])
    }

    @objc private func toggleSearchBar() {
        guard let bar = searchBar else { return }
        searchBarVisible.toggle()
        if searchBarVisible {
            bar.isHidden = false
            bar.alpha = 0
            UIView.animate(withDuration: 0.25) {
                bar.alpha = 1
                self.webView.frame.origin.y = bar.frame.maxY
            }
            bar.becomeFirstResponder()
            // Hide the search button
            view.viewWithTag(8888)?.isHidden = true
        } else {
            hideSearchBar()
        }
    }

    private func hideSearchBar() {
        guard let bar = searchBar else { return }
        bar.resignFirstResponder()
        UIView.animate(withDuration: 0.25, animations: {
            bar.alpha = 0
            self.webView.frame.origin.y = self.view.safeAreaInsets.top
        }) { _ in
            bar.isHidden = true
            bar.text = ""
            self.searchBarVisible = false
            // Show the search button again
            self.view.viewWithTag(8888)?.isHidden = false
        }
    }

    // UISearchBarDelegate
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        guard let query = searchBar.text, !query.isEmpty else { return }
        let safeQuery = query.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'")
        let js = """
        try {
            var found = window.find('\(safeQuery)');
            if (!found) {
                var searchInput = document.querySelector('input[type=search], input[name=s], input[name=q], input.search-field, #search-input, [role=search] input');
                if (searchInput) {
                    searchInput.value = '\(safeQuery)';
                    searchInput.dispatchEvent(new Event('input', {bubbles:true}));
                    var form = searchInput.closest('form');
                    if (form) form.submit();
                } else {
                    var url = new URL(window.location.href);
                    url.searchParams.set('s', '\(safeQuery)');
                    window.location.href = url.toString();
                }
            }
        } catch(e) { console.log('Search error: ' + e); }
        """
        webView.evaluateJavaScript(js, completionHandler: nil)
        searchBar.resignFirstResponder()
    }

    func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
        hideSearchBar()
    }

    // MARK: - Quick Action Observer
    private func setupQuickActionObserver() {
        NotificationCenter.default.addObserver(self, selector: #selector(handleQuickAction(_:)), name: NSNotification.Name("QuickAction"), object: nil)
    }

    @objc private func handleQuickAction(_ notification: Notification) {
        guard let action = notification.object as? String else { return }
        switch action {
        case "home":
            loadURL(baseURL)
        case "refresh":
            webView.reload()
        default:
            break
        }
    }

    // MARK: - Setup WebView
    private func setupWebView() {
        let config = WKWebViewConfiguration()

        // Preferences
        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = true
        config.defaultWebpagePreferences = prefs

        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        // JavaScript bridge
        let contentController = WKUserContentController()
        contentController.add(self, name: "share")
        contentController.add(self, name: "haptic")
        contentController.add(self, name: "clipboard")
        contentController.add(self, name: "log")
        contentController.add(self, name: "requestReview")
        contentController.add(self, name: "spotlight")
        contentController.add(self, name: "pushToken")
        contentController.add(self, name: "pushStatus")

        // Bridge API injection script
        let bridgeScript = BridgeHandler.generateBridgeScript(config: [
            "appName": "Home - Movix",
            "themeColor": "#8B5CF6",
            "enablePush": "true",
            "enableBiometric": "false",
            "enableOffline": "true",
        ])
        let bridgeUserScript = WKUserScript(source: bridgeScript, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        contentController.addUserScript(bridgeUserScript)

        config.userContentController = contentController

        // Persistent data store (cookies, localStorage)
        config.websiteDataStore = WKWebsiteDataStore.default()

        webView = WKWebView(frame: .zero, configuration: config)

        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.scrollView.delegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic

        // Transparent background during load
        webView.isOpaque = false
        webView.backgroundColor = .clear

        // Layout
        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])

        // Progress observation
        progressObservation = webView.observe(\.estimatedProgress, options: .new) { [weak self] webView, _ in
            let progress = Float(webView.estimatedProgress)
            self?.progressBar.setProgress(progress, animated: true)
            if progress >= 1.0 {
                UIView.animate(withDuration: 0.3, delay: 0.1, options: [], animations: {
                    self?.progressBar.alpha = 0
                }, completion: { _ in
                    self?.progressBar.setProgress(0, animated: false)
                })
            }
        }
    }

    // MARK: - Progress Bar
    private func setupProgressBar() {
        progressBar = UIProgressView(progressViewStyle: .bar)
        progressBar.progressTintColor = UIColor(red: 0.545, green: 0.361, blue: 0.965, alpha: 1.0)
        progressBar.trackTintColor = UIColor.clear
        progressBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(progressBar)
        NSLayoutConstraint.activate([
            progressBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            progressBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            progressBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            progressBar.heightAnchor.constraint(equalToConstant: 3),
        ])
        progressBar.alpha = 0
    }

    // MARK: - Pull-to-Refresh (Enhanced)
    private func setupRefreshControl() {
        refreshControl = UIRefreshControl()
        refreshControl.tintColor = UIColor(red: 0.545, green: 0.361, blue: 0.965, alpha: 1.0)
        refreshControl.addTarget(self, action: #selector(handleRefresh), for: .valueChanged)

        // Styled attributed title
        let attrs: [NSAttributedString.Key: Any] = [
            .foregroundColor: UIColor(red: 0.545, green: 0.361, blue: 0.965, alpha: 1.0).withAlphaComponent(0.7),
            .font: UIFont.preferredFont(forTextStyle: .caption2)
        ]
        refreshControl.attributedTitle = NSAttributedString(string: "Pull to refresh", attributes: attrs)

        webView.scrollView.refreshControl = refreshControl
    }

    @objc private func handleRefresh() {
        HapticManager.shared.play("medium")
        webView.reload()

        // Bounce animation on refresh
        UIView.animate(withDuration: 0.15, animations: {
            self.webView.transform = CGAffineTransform(scaleX: 0.98, y: 0.98)
        }) { _ in
            UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.5, initialSpringVelocity: 0.8, options: [], animations: {
                self.webView.transform = .identity
            })
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.refreshControl.endRefreshing()
        }
    }

    // MARK: - Swipe Navigation
    private func setupSwipeNavigation() {
        let swipeRight = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(handleSwipeBack(_:)))
        swipeRight.edges = .left
        view.addGestureRecognizer(swipeRight)
    }

    @objc private func handleSwipeBack(_ gesture: UIScreenEdgePanGestureRecognizer) {
        if gesture.state == .ended && webView.canGoBack {
            webView.goBack()
        }
    }

    // MARK: - Network Monitor
    private func setupNetworkMonitor() {
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                if path.status == .satisfied {
                    if self?.isOffline == true {
                        self?.isOffline = false
                        self?.hideOfflineView()
                        self?.loadURL(self?.baseURL ?? "")
                    }
                } else {
                    self?.isOffline = true
                }
            }
        }
        monitor.start(queue: DispatchQueue.global(qos: .utility))
        networkMonitor = monitor
    }

    // MARK: - Deep Links
    private func setupDeepLinkObserver() {
        NotificationCenter.default.addObserver(self, selector: #selector(handleDeepLink(_:)), name: NSNotification.Name("DeepLink"), object: nil)
    }

    @objc private func handleDeepLink(_ notification: Notification) {
        guard let url = notification.object as? URL else { return }
        loadURL(url.absoluteString)
    }

    // MARK: - Load URL
    private func loadURL(_ urlString: String) {
        guard let url = URL(string: urlString) else { return }
        let request = URLRequest(url: url, cachePolicy: isOffline ? .returnCacheDataElseLoad : .useProtocolCachePolicy)
        progressBar.alpha = 1
        progressBar.setProgress(0.1, animated: true)
        webView.load(request)
    }

    // MARK: - Offline View
    private func showOfflineView() {
        guard offlineView == nil else { return }

        if let htmlPath = Bundle.main.path(forResource: "offline", ofType: "html") {
            let htmlURL = URL(fileURLWithPath: htmlPath)
            webView.loadFileURL(htmlURL, allowingReadAccessTo: htmlURL.deletingLastPathComponent())
        }
    }

    private func hideOfflineView() {
        offlineView?.removeFromSuperview()
        offlineView = nil
    }

    // MARK: - JS Injection (post-load enhancements)
    private func injectEnhancements() {
        let script = """
        (function() {
            if (window.__myweb2app_injected) return;
            window.__myweb2app_injected = true;

            // 1. Remove cookie/GDPR/consent banners
            var cookieSelectors = [
                '[class*=cookie]','[id*=cookie]','[class*=consent]','[class*=gdpr]',
                '[class*=Cookie]','[id*=Cookie]','[class*=Consent]','[id*=consent]',
                '#cookie-law','#cookie-notice','.cc-banner','.cc-window',
                '#onetrust-banner-sdk','#onetrust-consent-sdk','.qc-cmp-ui-container',
                '.CookieConsent','#CybotCookiebotDialog','#cookie-bar',
                '[class*=CookieBanner]','[class*=cookie-banner]','[class*=cookieBar]',
                '[aria-label*=cookie]','[aria-label*=Cookie]','[data-testid*=cookie]',
                '.cmplz-cookiebanner','#cookie_notification','#js-cookie-consent',
                '#tarteaucitronRoot','#didomi-host','#axeptio_overlay'
            ];
            cookieSelectors.forEach(function(s) {
                try { document.querySelectorAll(s).forEach(function(el) { el.remove(); }); } catch(e) {}
            });

            // 2. Remove smart banners / app download banners
            ['[class*=smart-banner]','[class*=app-banner]','[id*=branch-banner]','[class*=smartbanner]',
             '[class*=app-download]','[class*=AppBanner]','[class*=download-app]',
             '.smartbanner','#smartbanner','meta[name=apple-itunes-app]'].forEach(function(s) {
                try { document.querySelectorAll(s).forEach(function(el) { el.remove(); }); } catch(e) {}
            });

            // 3. Fix viewport
            var vp = document.querySelector('meta[name=viewport]');
            if (!vp) { vp = document.createElement('meta'); vp.name = 'viewport'; document.head.appendChild(vp); }
            vp.content = 'width=device-width,initial-scale=1,maximum-scale=5,user-scalable=yes,viewport-fit=cover';

            // 4. Native-like touch behavior
            document.body.style.webkitTouchCallout = 'none';
            document.body.style.overscrollBehavior = 'contain';

            // 5. Smooth scrolling
            document.documentElement.style.scrollBehavior = 'smooth';
            document.documentElement.style.webkitOverflowScrolling = 'touch';

            // 6. Remove annoying overlays after delay
            setTimeout(function() {
                var overlays = document.querySelectorAll('[class*=popup],[class*=modal],[class*=overlay],[class*=interstitial]');
                overlays.forEach(function(el) {
                    var s = window.getComputedStyle(el);
                    if (s.position === 'fixed' && parseInt(s.zIndex) > 999 && el.offsetHeight > window.innerHeight * 0.3) {
                        el.remove();
                        document.body.style.overflow = 'auto';
                    }
                });
            }, 2000);

            // 7. Fix images for mobile
            document.querySelectorAll('img').forEach(function(img) {
                if (!img.loading) img.loading = 'lazy';
                img.style.maxWidth = '100%';
                img.style.height = 'auto';
            });

            // 8. Fix target=_blank for internal links
            document.querySelectorAll('a[target=_blank]').forEach(function(a) {
                if (a.hostname === location.hostname) a.removeAttribute('target');
            });

            // 9. Remove body scroll lock from overlays
            var bodyObs = new MutationObserver(function() {
                if (document.body.style.overflow === 'hidden' || document.body.style.position === 'fixed') {
                    var hasVisibleModal = document.querySelector('[class*=modal][style*=display]');
                    if (!hasVisibleModal) {
                        document.body.style.overflow = 'auto';
                        document.body.style.position = '';
                    }
                }
            });
            bodyObs.observe(document.body, { attributes: true, attributeFilter: ['style'] });

            // 10. Active state feedback for buttons/links
            document.addEventListener('touchstart', function(e) {
                var t = e.target.closest('a,button,[role=button],[onclick]');
                if (t) {
                    t.style.transition = 'transform 0.1s, opacity 0.1s';
                    t.style.transform = 'scale(0.97)';
                    t.style.opacity = '0.8';
                }
            }, { passive: true });
            document.addEventListener('touchend', function(e) {
                var t = e.target.closest('a,button,[role=button],[onclick]');
                if (t) { t.style.transform = ''; t.style.opacity = ''; }
            }, { passive: true });

            // 11. Hide address/url bar elements
            var wb = document.querySelector('[class*=address-bar],[class*=url-bar],[id*=address-bar]');
            if (wb) wb.style.display = 'none';

            

            
        })();
        """

        webView.evaluateJavaScript(script, completionHandler: nil)
    }

    // MARK: - WKNavigationDelegate
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        progressBar.alpha = 1
        UIView.animate(withDuration: 0.1) {
            webView.alpha = 0.85
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        
        UIView.animate(withDuration: 0.3, delay: 0.1, options: [], animations: {
            self.progressBar.alpha = 0
        })
        UIView.animate(withDuration: 0.2) {
            webView.alpha = 1
        }
        isOffline = false
        hideOfflineView()
        injectEnhancements()
        applyDarkModeToWebView()
        contentSizeCategoryDidChange()

        // Index current page in Spotlight
        webView.evaluateJavaScript("document.title") { [weak self] result, _ in
            if let title = result as? String, !title.isEmpty {
                let url = webView.url?.absoluteString ?? self?.baseURL ?? ""
                AppDelegate.indexContent(title: title, description: "", url: url)
            }
        }

        // Persist cookies
        WKWebsiteDataStore.default().httpCookieStore.getAllCookies { _ in }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let nsError = error as NSError
        if nsError.code != NSURLErrorCancelled {
            isOffline = true
            showOfflineView()
        }
        UIView.animate(withDuration: 0.3) {
            self.progressBar.alpha = 0
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel)
            return
        }

        let scheme = url.scheme?.lowercased() ?? ""
        let host = url.host?.lowercased() ?? ""
        let urlString = url.absoluteString

        // Handle native schemes: tel, mailto, sms, facetime
        if ["tel", "mailto", "sms", "facetime"].contains(scheme) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            decisionHandler(.cancel)
            return
        }

        // Handle App Store links (itms-apps, itms-appss, apps.apple.com)
        if ["itms-apps", "itms-appss"].contains(scheme) || (host.contains("apps.apple.com")) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            decisionHandler(.cancel)
            return
        }

        // Handle WhatsApp deep links (whatsapp://, wa.me, api.whatsapp.com)
        if scheme == "whatsapp" || host.contains("wa.me") || host.contains("api.whatsapp.com") {
            openNativeApp(
                nativeURL: scheme == "whatsapp" ? url : URL(string: "whatsapp://send?text=\(urlString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")"),
                fallbackURL: URL(string: "https://apps.apple.com/app/whatsapp-messenger/id310633997"),
                originalURL: url
            )
            decisionHandler(.cancel)
            return
        }

        // Handle Google Maps / Apple Maps (geo:, maps.google.com, maps.apple.com)
        if scheme == "geo" || host.contains("maps.google.com") || host.contains("maps.apple.com") || (host.contains("google.com") && urlString.contains("/maps/")) {
            if scheme == "geo" {
                // Convert geo: to Apple Maps URL
                let coordString = urlString.replacingOccurrences(of: "geo:", with: "")
                if let mapsURL = URL(string: "http://maps.apple.com/?ll=\(coordString)") {
                    UIApplication.shared.open(mapsURL, options: [:], completionHandler: nil)
                }
            } else {
                // Try Google Maps app first, fallback to Apple Maps
                openNativeApp(
                    nativeURL: URL(string: "comgooglemaps://\(url.query.map { "?\($0)" } ?? "")"),
                    fallbackURL: url,
                    originalURL: url
                )
            }
            decisionHandler(.cancel)
            return
        }

        // Handle Instagram links
        if host.contains("instagram.com") {
            openNativeApp(
                nativeURL: URL(string: "instagram://app"),
                fallbackURL: URL(string: "https://apps.apple.com/app/instagram/id389801252"),
                originalURL: url
            )
            decisionHandler(.cancel)
            return
        }

        // Handle YouTube links (youtube.com, youtu.be)
        if host.contains("youtube.com") || host.contains("youtu.be") {
            openNativeApp(
                nativeURL: URL(string: "youtube://\(url.path)"),
                fallbackURL: URL(string: "https://apps.apple.com/app/youtube/id544007664"),
                originalURL: url
            )
            decisionHandler(.cancel)
            return
        }

        // Handle Twitter/X links
        if host.contains("twitter.com") || host == "x.com" || host.hasSuffix(".x.com") {
            openNativeApp(
                nativeURL: URL(string: "twitter://"),
                fallbackURL: URL(string: "https://apps.apple.com/app/x/id333903271"),
                originalURL: url
            )
            decisionHandler(.cancel)
            return
        }

        // Handle Telegram links (tg://, t.me)
        if scheme == "tg" || host.contains("t.me") {
            let telegramNative: URL?
            if scheme == "tg" {
                telegramNative = url
            } else {
                // Convert t.me/username to tg://resolve?domain=username
                let username = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                telegramNative = URL(string: "tg://resolve?domain=\(username)")
            }
            openNativeApp(
                nativeURL: telegramNative,
                fallbackURL: URL(string: "https://apps.apple.com/app/telegram-messenger/id686449807"),
                originalURL: url
            )
            decisionHandler(.cancel)
            return
        }

        // Handle Facebook links (EXCLUDE OAuth callback URLs)
        if host.contains("facebook.com") {
            let isOAuth = urlString.contains("/dialog/") || urlString.contains("/login") ||
                          urlString.contains("/oauth") || urlString.contains("redirect_uri") ||
                          urlString.contains("response_type")
            if isOAuth {
                // Keep OAuth flows in WebView
                decisionHandler(.allow)
                return
            }
            openNativeApp(
                nativeURL: URL(string: "fb://"),
                fallbackURL: URL(string: "https://apps.apple.com/app/facebook/id284882215"),
                originalURL: url
            )
            decisionHandler(.cancel)
            return
        }

        // Handle blob URLs (file downloads)
        if scheme == "blob" {
            decisionHandler(.allow)
            return
        }

        // Keep internal navigation in WebView
        if host.hasSuffix(allowedHost) || host == allowedHost {
            decisionHandler(.allow)
            return
        }

        // OAuth/payment domains: keep in WebView
        let oauthDomains = ["accounts.google.com", "apple.com", "stripe.com", "paypal.com", "checkout."]
        if oauthDomains.contains(where: { host.contains($0) }) {
            decisionHandler(.allow)
            return
        }

        // External links -> Safari
        if scheme == "https" || scheme == "http" {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            decisionHandler(.cancel)
            return
        }

        decisionHandler(.allow)
    }

    // MARK: - Native App Bridge
    /// Try to open a native app URL scheme. If the app is not installed, fall back to the fallback URL (App Store or Safari).
    private func openNativeApp(nativeURL: URL?, fallbackURL: URL?, originalURL: URL) {
        guard let nativeURL = nativeURL else {
            // No native URL scheme, open original in Safari
            UIApplication.shared.open(originalURL, options: [:], completionHandler: nil)
            return
        }

        UIApplication.shared.open(nativeURL, options: [.universalLinksOnly: false]) { success in
            if !success {
                // Native app not installed, try fallback
                let fallback = fallbackURL ?? originalURL
                UIApplication.shared.open(fallback, options: [:], completionHandler: nil)
            }
        }
    }

    // MARK: - Download handling
    @available(iOS 14.5, *)
    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self as? WKDownloadDelegate
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if let mimeType = navigationResponse.response.mimeType {
            let downloadMimes = ["application/pdf", "application/zip", "application/octet-stream",
                                 "application/vnd.ms-excel", "application/msword",
                                 "application/vnd.openxmlformats"]
            if downloadMimes.contains(where: { mimeType.contains($0) }) && !navigationResponse.canShowMIMEType {
                if #available(iOS 14.5, *) {
                    decisionHandler(.download)
                    return
                }
            }
        }
        decisionHandler(.allow)
    }

    // MARK: - WKUIDelegate

    // File upload support (<input type="file">)
    @available(iOS 18.4, *)
    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
        picker.allowsMultipleSelection = parameters.allowsMultipleSelection
        picker.delegate = self
        fileUploadCompletion = { urls in
            completionHandler(urls.isEmpty ? nil : urls)
        }
        present(picker, animated: true)
    }

    // UIDocumentPickerDelegate
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        fileUploadCompletion?(urls)
        fileUploadCompletion = nil
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        fileUploadCompletion?([])
        fileUploadCompletion = nil
    }

    // Alert/Confirm/Prompt
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
        let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        alert.addTextField { tf in tf.text = defaultText }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            completionHandler(alert.textFields?.first?.text)
        })
        present(alert, animated: true)
    }

    // window.open support
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url {
            let host = url.host ?? ""
            if host.hasSuffix(allowedHost) || host == allowedHost {
                webView.load(navigationAction.request)
            } else {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            }
        }
        return nil
    }

    // MARK: - Context Menu (3D Touch / Long Press on links)
    @available(iOS 13.0, *)
    func webView(_ webView: WKWebView, contextMenuConfigurationForElement elementInfo: WKContextMenuElementInfo, completionHandler: @escaping (UIContextMenuConfiguration?) -> Void) {
        guard let url = elementInfo.linkURL else {
            completionHandler(nil)
            return
        }

        let config = UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in
            let openAction = UIAction(title: "Open", image: UIImage(systemName: "safari")) { [weak self] _ in
                self?.loadURL(url.absoluteString)
            }

            let openExternalAction = UIAction(title: "Open in Safari", image: UIImage(systemName: "arrow.up.right.square")) { _ in
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            }

            let copyAction = UIAction(title: "Copy Link", image: UIImage(systemName: "doc.on.doc")) { _ in
                UIPasteboard.general.url = url
                HapticManager.shared.play("success")
            }

            let shareAction = UIAction(title: "Share...", image: UIImage(systemName: "square.and.arrow.up")) { [weak self] _ in
                let ac = UIActivityViewController(activityItems: [url], applicationActivities: nil)
                ac.popoverPresentationController?.sourceView = self?.view
                self?.present(ac, animated: true)
            }

            return UIMenu(title: url.absoluteString, children: [openAction, openExternalAction, copyAction, shareAction])
        }

        completionHandler(config)
    }

    // MARK: - Picture-in-Picture Support
    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(.prompt)
    }

    // MARK: - WKScriptMessageHandler (JS Bridge)
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        switch message.name {
        case "share":
            guard let body = message.body as? [String: String] else { return }
            let title = body["title"] ?? ""
            let text = body["text"] ?? ""
            let urlString = body["url"] ?? webView.url?.absoluteString ?? baseURL

            var items: [Any] = []
            if !text.isEmpty { items.append(text) }
            if let url = URL(string: urlString) { items.append(url) }
            if items.isEmpty && !title.isEmpty { items.append(title) }

            let ac = UIActivityViewController(activityItems: items, applicationActivities: nil)
            ac.popoverPresentationController?.sourceView = view
            present(ac, animated: true)

        case "haptic":
            let type = message.body as? String ?? "light"
            HapticManager.shared.play(type)

        case "clipboard":
            if let text = message.body as? String {
                UIPasteboard.general.string = text
            }

        case "log":
            if let msg = message.body as? String {
                print("[My Web2App JS]", msg)
            }

        case "requestReview":
            if #available(iOS 14.0, *) {
                if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
                    SKStoreReviewController.requestReview(in: scene)
                }
            } else {
                SKStoreReviewController.requestReview()
            }

        case "spotlight":
            guard let body = message.body as? [String: String] else { return }
            let title = body["title"] ?? "Home - Movix"
            let desc = body["description"] ?? ""
            let url = body["url"] ?? webView.url?.absoluteString ?? baseURL
            AppDelegate.indexContent(title: title, description: desc, url: url)

        case "pushToken":
            // JS requests the push token
            if let token = PushHandler.shared.deviceToken {
                let js = "window.__myweb2app_push_token = '\(token)';"
                webView.evaluateJavaScript(js, completionHandler: nil)
            }

        case "pushStatus":
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                let status = settings.authorizationStatus == .authorized ? "granted" : "denied"
                DispatchQueue.main.async {
                    let js = "window.__myweb2app_push_status = '\(status)';"
                    webView.evaluateJavaScript(js, completionHandler: nil)
                }
            }

        default:
            break
        }
    }

    // MARK: - Helpers
    private func colorBrightness(_ color: UIColor) -> CGFloat {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        return sqrt(r * r * 0.241 + g * g * 0.691 + b * b * 0.068)
    }


    // MARK: - Bottom Tabs Navigation
    private var bottomTabBar: UIView?
    private var tabButtons: [UIButton] = []
    private var tabURLs: [String] = []
    private var activeTabIndex: Int = 0

    private func setupBottomTabs() {
        let tabBar = UIView()
        tabBar.backgroundColor = .systemBackground
        tabBar.translatesAutoresizingMaskIntoConstraints = false

        // Top border
        let border = UIView()
        border.backgroundColor = UIColor.separator
        border.translatesAutoresizingMaskIntoConstraints = false
        tabBar.addSubview(border)
        NSLayoutConstraint.activate([
            border.topAnchor.constraint(equalTo: tabBar.topAnchor),
            border.leadingAnchor.constraint(equalTo: tabBar.leadingAnchor),
            border.trailingAnchor.constraint(equalTo: tabBar.trailingAnchor),
            border.heightAnchor.constraint(equalToConstant: 0.5),
        ])

        let tabStack = UIStackView()
        tabStack.axis = .horizontal
        tabStack.distribution = .fillEqually
        tabStack.alignment = .center
        tabStack.translatesAutoresizingMaskIntoConstraints = false
        tabBar.addSubview(tabStack)
        NSLayoutConstraint.activate([
            tabStack.topAnchor.constraint(equalTo: tabBar.topAnchor, constant: 4),
            tabStack.leadingAnchor.constraint(equalTo: tabBar.leadingAnchor),
            tabStack.trailingAnchor.constraint(equalTo: tabBar.trailingAnchor),
            tabStack.bottomAnchor.constraint(equalTo: tabBar.safeAreaLayoutGuide.bottomAnchor, constant: -4),
        ])

        tabURLs = ["/"]

        let tab0 = createTabButton(
            index: 0,
            label: "Accueil",
            icon: "house.fill",
            url: "/"
        )
        tabStack.addArrangedSubview(tab0)

        view.addSubview(tabBar)
        NSLayoutConstraint.activate([
            tabBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            tabBar.heightAnchor.constraint(equalToConstant: 83),
        ])

        bottomTabBar = tabBar
        updateTabSelection(0)

        // Adjust webView bottom constraint
        webView.translatesAutoresizingMaskIntoConstraints = true
        webView.frame = CGRect(
            x: 0, y: 0,
            width: view.bounds.width,
            height: view.bounds.height - 83
        )
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    }

    private func createTabButton(index: Int, label: String, icon: String, url: String) -> UIButton {
        let button = UIButton(type: .system)
        button.tag = index

        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: icon)?.withConfiguration(
            UIImage.SymbolConfiguration(pointSize: 22, weight: .medium)
        )
        config.title = label
        config.imagePlacement = .top
        config.imagePadding = 2
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var updated = attrs
            updated.font = UIFont.systemFont(ofSize: 10, weight: .medium)
            return updated
        }
        button.configuration = config
        button.tintColor = .secondaryLabel
        button.addTarget(self, action: #selector(tabButtonTapped(_:)), for: .touchUpInside)
        tabButtons.append(button)
        return button
    }

    @objc private func tabButtonTapped(_ sender: UIButton) {
        let index = sender.tag
        guard index < tabURLs.count else { return }
        activeTabIndex = index
        updateTabSelection(index)
        loadURL(tabURLs[index])
        HapticManager.shared.play("light")
    }

    private func updateTabSelection(_ index: Int) {
        let themeColor = hexToColor("#8B5CF6")
        for (i, btn) in tabButtons.enumerated() {
            btn.tintColor = i == index ? themeColor : .secondaryLabel
        }
    }

    private func hexToColor(_ hex: String) -> UIColor {
        var hexStr = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if hexStr.hasPrefix("#") { hexStr.removeFirst() }
        guard hexStr.count == 6 else { return .systemPurple }
        var rgb: UInt64 = 0
        Scanner(string: hexStr).scanHexInt64(&rgb)
        return UIColor(
            red: CGFloat((rgb >> 16) & 0xFF) / 255.0,
            green: CGFloat((rgb >> 8) & 0xFF) / 255.0,
            blue: CGFloat(rgb & 0xFF) / 255.0,
            alpha: 1.0
        )
    }
}
