import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../theme/app_colors.dart';

class InAppWebScreen extends StatefulWidget {
  const InAppWebScreen({
    super.key,
    required this.title,
    required this.url,
  });

  final String title;
  final String url;

  @override
  State<InAppWebScreen> createState() => _InAppWebScreenState();
}

class _InAppWebScreenState extends State<InAppWebScreen> {
  late final WebViewController _controller;
  int _progress = 0;
  bool _hasError = false;
  bool _canGoBack = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF070B18))
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (mounted) {
              setState(() => _progress = progress);
            }
          },
          onPageStarted: (_) {
            if (mounted) {
              setState(() {
                _hasError = false;
                _progress = 0;
              });
            }
            _refreshCanGoBack();
          },
          onPageFinished: (_) {
            if (mounted) {
              setState(() => _progress = 100);
            }
            _controller.runJavaScript(
              "document.querySelectorAll('a[target=_blank]').forEach(function(link){link.removeAttribute('target');});"
              "window.open=function(url){if(url){window.location.href=url;}return window;};",
            ).catchError((_) {});
            _refreshCanGoBack();
          },
          onUrlChange: (_) => _refreshCanGoBack(),
          onWebResourceError: (error) {
            if (error.isForMainFrame == true && mounted) {
              setState(() => _hasError = true);
            }
          },
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri == null) {
              return NavigationDecision.prevent;
            }
            if (uri.scheme == 'http' || uri.scheme == 'https') {
              // Keep website pages, sign-in redirects and payment return URLs
              // inside the application instead of sending users to a browser.
              return NavigationDecision.navigate;
            }
            if (uri.scheme == 'tel' || uri.scheme == 'mailto') {
              launchUrl(uri, mode: LaunchMode.externalApplication);
            }
            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  Future<void> _refreshCanGoBack() async {
    try {
      final canGoBack = await _controller.canGoBack();
      if (mounted && canGoBack != _canGoBack) {
        setState(() => _canGoBack = canGoBack);
      }
    } catch (_) {}
  }

  Future<void> _goBack() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
    } else if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _retry() async {
    setState(() {
      _hasError = false;
      _progress = 0;
    });
    await _controller.reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return PopScope(
      canPop: !_canGoBack,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _goBack();
      },
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
        backgroundColor: c.background,
        appBar: AppBar(
          title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          leading: IconButton(
            tooltip: 'بازگشت',
            onPressed: _goBack,
            icon: const Icon(Icons.arrow_forward_rounded),
          ),
          actions: [
            IconButton(
              tooltip: 'بارگذاری دوباره',
              onPressed: _retry,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(2),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 2,
              child: _progress < 100
                  ? LinearProgressIndicator(
                      value: _progress == 0 ? null : _progress / 100,
                      backgroundColor: c.surface,
                      color: c.secondary,
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
        body: Stack(
          children: [
            WebViewWidget(controller: _controller),
            if (_hasError)
              Positioned.fill(
                child: ColoredBox(
                  color: c.background,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.wifi_off_rounded, size: 44, color: c.muted),
                          const SizedBox(height: 14),
                          Text(
                            'بارگذاری صفحه انجام نشد',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            'اتصال اینترنت را بررسی کن و دوباره تلاش کن.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.muted),
                          ),
                          const SizedBox(height: 18),
                          FilledButton.icon(
                            onPressed: _retry,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('تلاش دوباره'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      ),
    );
  }
}
