import Foundation

/// Provides a unified JavaScript API for web content to communicate with native iOS features.
/// Injected at document start so it's available before any web content loads.
class BridgeHandler {

    /// Generate the JS bridge script that exposes window.My Web2App
    static func generateBridgeScript(config: [String: String]) -> String {
        return """
        (function() {
            'use strict';
            if (window.My Web2App) return;

            window.My Web2App = {
                platform: 'ios',
                version: '1.0',
                appName: '\(config["appName"] ?? "")',

                // Share via native share sheet
                share: function(data) {
                    return new Promise(function(resolve) {
                        window.webkit.messageHandlers.share.postMessage({
                            title: (data && data.title) || '',
                            text: (data && data.text) || '',
                            url: (data && data.url) || location.href
                        });
                        resolve();
                    });
                },

                // Haptic feedback
                haptic: function(type) {
                    window.webkit.messageHandlers.haptic.postMessage(type || 'light');
                },

                // Copy to clipboard
                clipboard: function(text) {
                    window.webkit.messageHandlers.clipboard.postMessage(text);
                },

                // Console log bridge
                log: function(msg) {
                    window.webkit.messageHandlers.log.postMessage(String(msg));
                },

                // Push notification helpers
                push: {
                    getToken: function() {
                        window.webkit.messageHandlers.pushToken.postMessage('');
                        return new Promise(function(resolve) {
                            var check = setInterval(function() {
                                if (window.__myweb2app_push_token) {
                                    clearInterval(check);
                                    resolve(window.__myweb2app_push_token);
                                }
                            }, 100);
                            setTimeout(function() { clearInterval(check); resolve(null); }, 5000);
                        });
                    },
                    getStatus: function() {
                        window.webkit.messageHandlers.pushStatus.postMessage('');
                        return new Promise(function(resolve) {
                            var check = setInterval(function() {
                                if (window.__myweb2app_push_status) {
                                    clearInterval(check);
                                    resolve(window.__myweb2app_push_status);
                                }
                            }, 100);
                            setTimeout(function() { clearInterval(check); resolve('unknown'); }, 5000);
                        });
                    }
                },

                // Biometric authentication
                biometric: {
                    authenticate: function(reason) {
                        window.webkit.messageHandlers.biometric.postMessage(reason || 'Authentication required');
                        return new Promise(function(resolve) {
                            var check = setInterval(function() {
                                if (window.__myweb2app_biometric_result) {
                                    clearInterval(check);
                                    var result = window.__myweb2app_biometric_result;
                                    window.__myweb2app_biometric_result = null;
                                    resolve(result);
                                }
                            }, 100);
                            setTimeout(function() { clearInterval(check); resolve({ success: false, error: 'timeout' }); }, 30000);
                        });
                    }
                },

                // Request App Store review dialog
                requestReview: function() {
                    window.webkit.messageHandlers.requestReview.postMessage('');
                },






                // Index content in Spotlight search
                spotlightIndex: function(data) {
                    window.webkit.messageHandlers.spotlight.postMessage({
                        title: (data && data.title) || document.title,
                        description: (data && data.description) || '',
                        url: (data && data.url) || location.href
                    });
                },

                // Check if dark mode is active
                isDarkMode: function() {
                    return window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches;
                },

                // Callback for native theme changes (set by web app)
                onThemeChange: null
            };

            // Override navigator.share with native share
            navigator.share = function(data) { return window.My Web2App.share(data); };
            navigator.canShare = function() { return true; };

            // Dispatch ready event
            document.dispatchEvent(new CustomEvent('myweb2app:ready', { detail: window.My Web2App }));
        })();
        """
    }
}
