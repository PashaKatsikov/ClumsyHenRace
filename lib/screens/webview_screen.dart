import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/theme.dart';
import '../widgets/game_button.dart';

/// In-app browser for the Privacy Policy and Support pages.
class WebViewScreen extends StatefulWidget {
  const WebViewScreen({super.key, required this.title, required this.url});

  final String title;
  final String url;

  static const privacyUrl = 'https://clumsyhenrace.com/privacy-policy.html';
  static const supportUrl = 'https://clumsyhenrace.com/support.html';

  @override
  State<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<WebViewScreen> {
  late final WebViewController _controller;
  bool _loading = true;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(AppColors.cream)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _loading = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
          onWebResourceError: (_) {
            if (mounted) {
              setState(() {
                _loading = false;
                _error = true;
              });
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: Column(
          children: [
            _header(context),
            Expanded(
              child: Stack(
                children: [
                  if (!_error) WebViewWidget(controller: _controller),
                  if (_error) _errorView(),
                  if (_loading && !_error)
                    const Center(
                      child: CircularProgressIndicator(color: AppColors.orange),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: const BoxDecoration(
        color: AppColors.orange,
        border: Border(bottom: BorderSide(color: AppColors.brownDark, width: 3)),
      ),
      child: Row(
        children: [
          RoundIconButton(
            icon: Icons.arrow_back_rounded,
            size: 44,
            onTap: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: Center(
              child: OutlinedGameText(
                widget.title,
                fontSize: 22,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }

  Widget _errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 64, color: AppColors.brown),
            const SizedBox(height: 16),
            const OutlinedGameText(
              'No connection',
              fontSize: 22,
              color: AppColors.brown,
              strokeColor: AppColors.cream,
              strokeWidth: 3,
            ),
            const SizedBox(height: 8),
            Text(
              "Please check your internet and try again.",
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.brown.withValues(alpha: 0.8)),
            ),
            const SizedBox(height: 20),
            GameButton(
              label: 'Retry',
              width: 160,
              onTap: () {
                setState(() {
                  _error = false;
                  _loading = true;
                });
                _controller.loadRequest(Uri.parse(widget.url));
              },
            ),
          ],
        ),
      ),
    );
  }
}
