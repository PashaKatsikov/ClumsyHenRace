import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../coop_settings.dart';
import '../model/whisper.dart';
import '../wire/chime_center.dart';
import '../wire/coop_vault.dart';
import '../wire/reach_sensor.dart';
import '../wire/roost_identity.dart';
import 'signal_lost.dart';

/// Full-screen browser shell.
///
/// Owns the cold-launch viewport warm-up, a single page-tuning injection, the
/// rotation hand-off, offline detection and the back gesture.
class OuterShell extends StatefulWidget {
  const OuterShell({
    super.key,
    required this.destination,
    required this.vault,
    required this.sensor,
    required this.chime,
    required this.identity,
    this.fromColdTap = false,
    this.nestBuilder,
  });

  final String destination;
  final CoopVault vault;
  final ReachSensor sensor;
  final ChimeCenter chime;
  final RoostIdentity identity;
  final bool fromColdTap;

  /// Route back into the native game, offered when the connection drops.
  final WidgetBuilder? nestBuilder;

  @override
  State<OuterShell> createState() => _OuterShellState();
}

class _OuterShellState extends State<OuterShell> with WidgetsBindingObserver {
  /// How long after a rotation the page is nudged, if it needs one at all.
  static const Duration _reflowCheck = Duration(milliseconds: 420);

  /// Time for immersive mode to settle before a cold-launch page is mounted.
  static const Duration _coldSettle = Duration(milliseconds: 360);

  /// Grace period after load before the one-off post-layout nudge.
  static const Duration _postLoadNudge = Duration(milliseconds: 1120);

  /// How many times a redirect loop is re-entered before giving up.
  static const int _redirectCeiling = 2;

  static const Set<String> _inlineSchemes = <String>{
    'http',
    'https',
    'about',
    'data',
    'blob',
  };

  late final WebViewController _browser;
  StreamSubscription<List<ConnectivityResult>>? _transportSub;

  bool _frameReady = false;
  bool _coldReloadDone = false;
  bool _leaving = false;
  int _redirects = 0;
  String? _mainUrl;
  Size? _lastFrame;
  Timer? _reflowTimer;
  Timer? _postLoadTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _armImmersive();
    SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    _browser = _buildBrowser();
    _wireNotifications();
    _wireTransport();

    if (widget.fromColdTap) {
      unawaited(_settleColdFrame());
    } else {
      _frameReady = true;
      unawaited(_browser.loadRequest(Uri.parse(widget.destination)));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Seed the reference frame so the very first rotation is covered like
      // every later one.
      _lastFrame = View.of(context).physicalSize;
      unawaited(_drainQueued());
    });
  }

  WebViewController _buildBrowser() {
    // Inline playback is a native capability here, so the shell does not have
    // to script it into every page it opens.
    final params = Platform.isIOS
        ? WebKitWebViewControllerCreationParams(
            allowsInlineMediaPlayback: true,
            mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
          )
        : const PlatformWebViewControllerCreationParams();

    final browser = WebViewController.fromPlatformCreationParams(
      params,
      onPermissionRequest: (request) => request.grant(),
    )
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setUserAgent(widget.identity.signature)
      ..enableZoom(false)
      ..setNavigationDelegate(_delegate());

    final platform = browser.platform;
    if (platform is WebKitWebViewController) {
      platform.setAllowsBackForwardNavigationGestures(true);
    }
    return browser;
  }

  void _wireNotifications() {
    widget.chime.onDestination = (raw) {
      if (!mounted || !CoopSettings.acceptsDestination(raw)) return;
      _browser.loadRequest(Uri.parse(raw));
    };
  }

  void _wireTransport() {
    _transportSub = widget.sensor.transportChanges.listen((links) {
      // Connectivity being definitively gone is authoritative — go straight to
      // the offline screen. A reachability probe would hang for seconds while
      // offline, long enough for the browser to paint its own error page.
      if (links.every((link) => link == ConnectivityResult.none)) {
        unawaited(_leaveForOffline());
      }
    });
  }

  void _armImmersive() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  /// Lets immersive mode settle in the phone's *current* orientation before the
  /// page mounts, so the viewport is measured once and correctly. Never forces
  /// a rotation to trigger the recalculation — that makes a cold tap open
  /// sideways and then visibly flip.
  Future<void> _settleColdFrame() async {
    _armImmersive();
    await Future<void>.delayed(_coldSettle);
    if (!mounted) return;
    setState(() => _frameReady = true);
    await _browser.loadRequest(Uri.parse(widget.destination));
  }

  // ── Rotation ──────────────────────────────────────────────────────────────

  @override
  void didChangeMetrics() {
    if (!mounted) return;
    final frame = View.of(context).physicalSize;
    final previous = _lastFrame;
    _lastFrame = frame;

    // Safe-area insets change with the metrics, so rebuild either way.
    setState(() {});

    final turned = previous != null &&
        (previous.width < previous.height) != (frame.width < frame.height);
    if (turned) _onRotated();
  }

  /// WKWebView can hold the pre-rotation viewport for a few hundred
  /// milliseconds, so once the native frame has settled the page is checked
  /// and only nudged if it is still measuring the old width.
  void _onRotated() {
    _armImmersive();
    _reflowTimer?.cancel();
    _reflowTimer = Timer(_reflowCheck, () {
      if (!mounted) return;
      unawaited(_nudgeIfDrifted());
    });
  }

  /// Only re-fires layout events when the page is still measuring the previous
  /// orientation. Firing them unconditionally makes engines that rebuild their
  /// scene on every resize do it twice, which is visible as a jolt.
  Future<void> _nudgeIfDrifted() async {
    final media = MediaQuery.maybeOf(context);
    if (media == null) return;
    final inset = media.viewPadding;
    final expected =
        (media.size.width - inset.left - inset.right).round();
    try {
      await _browser.runJavaScript(
        '(function(){'
        'var w=Math.round(window.innerWidth);'
        'if(Math.abs(w-$expected)<=2)return;'
        'window.dispatchEvent(new Event("resize"));'
        'if(window.visualViewport)'
        'window.visualViewport.dispatchEvent(new Event("resize"));'
        '})();',
      );
    } catch (_) {}
  }

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _armImmersive();
    unawaited(_drainQueued());
  }

  Future<void> _drainQueued() async {
    final queued = await widget.vault.takeQueuedDestination();
    if (!mounted || queued == null) return;
    await _browser.loadRequest(Uri.parse(queued));
  }

  // ── Navigation ────────────────────────────────────────────────────────────

  NavigationDelegate _delegate() {
    return NavigationDelegate(
      onPageStarted: (url) => _mainUrl = url,
      onPageFinished: (_) {
        _redirects = 0;
        unawaited(_applyShellTweaks());
        _scheduleSettleAfterLoad();
      },
      onWebResourceError: _onLoadError,
      onNavigationRequest: (request) {
        final uri = Uri.tryParse(request.url);
        if (uri == null) return NavigationDecision.prevent;
        if (_inlineSchemes.contains(uri.scheme)) {
          if (request.isMainFrame) _mainUrl = request.url;
          return NavigationDecision.navigate;
        }
        // Anything else (tel:, mailto:, a bank app) belongs to the system, and
        // javascript: never gets to run through a navigation.
        if (uri.scheme != 'javascript') {
          unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));
        }
        return NavigationDecision.prevent;
      },
    );
  }

  void _scheduleSettleAfterLoad() {
    _postLoadTimer?.cancel();
    _postLoadTimer = Timer(_postLoadNudge, () async {
      if (!mounted) return;
      setState(() {});
      await _nudgeIfDrifted();
      if (widget.fromColdTap && !_coldReloadDone) {
        _coldReloadDone = true;
        await _browser.reload();
      }
    });
  }

  void _onLoadError(WebResourceError error) {
    // -999 means a newer navigation superseded this one.
    if (error.errorCode == -999) return;

    final description = error.description.toLowerCase();
    final redirectLoop = error.errorCode == -1007 ||
        description.contains('too_many_redirects') ||
        description.contains('too many redirects');
    if (redirectLoop && _mainUrl != null && _redirects < _redirectCeiling) {
      _redirects++;
      whisper(() => 'coop:shell redirect loop, retry $_redirects');
      _browser.loadRequest(Uri.parse(_mainUrl!));
      return;
    }

    // WKWebView reports isForMainFrame as null for some main navigations;
    // treating null as a sub-frame would swallow real failures and leave the
    // app looking frozen.
    if (!(error.isForMainFrame ?? true)) return;
    unawaited(_probeThenLeave());
  }

  /// Load errors can be transient, so confirm the outage before leaving.
  Future<void> _probeThenLeave() async {
    if (_leaving) return;
    bool online;
    try {
      online = await widget.sensor.reachable();
    } catch (_) {
      online = false;
    }
    if (online) return;
    await _leaveForOffline();
  }

  Future<void> _leaveForOffline() async {
    if (_leaving || !mounted) return;
    _leaving = true;

    String resumeAt;
    try {
      resumeAt = await _browser.currentUrl() ?? widget.destination;
    } catch (_) {
      resumeAt = widget.destination;
    }
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => SignalLostPage(
          sensor: widget.sensor,
          nestBuilder: widget.nestBuilder,
          retryBuilder: (_) => OuterShell(
            destination: resumeAt,
            vault: widget.vault,
            sensor: widget.sensor,
            chime: widget.chime,
            identity: widget.identity,
            nestBuilder: widget.nestBuilder,
          ),
        ),
      ),
    );
  }

  // ── Page tuning ───────────────────────────────────────────────────────────

  /// One pass that makes a web page behave like a native screen: neutral
  /// safe-area variables, a pinned scale, no tap highlight or callout, fields
  /// that stay above the keyboard and never trigger focus zoom.
  ///
  /// It is a single guarded bundle rather than a chain of separate scripts, so
  /// a page that rewrites its head only has to be re-tuned once.
  Future<void> _applyShellTweaks() async {
    try {
      await _browser.runJavaScript(_shellScript);
    } catch (_) {}
  }

  static const String _shellScript = r'''
(function () {
  var root = window;
  if (root.__coopShellReady) return;
  root.__coopShellReady = true;

  var SHEET_ID = 'coop-shell-sheet';
  var VIEWPORT =
    'width=device-width, initial-scale=1.0, maximum-scale=1.0, ' +
    'minimum-scale=1.0, user-scalable=no, viewport-fit=contain';

  var RULES = [
    ':root{',
    '--safe-area-inset-top:0px!important;',
    '--safe-area-inset-right:0px!important;',
    '--safe-area-inset-bottom:0px!important;',
    '--safe-area-inset-left:0px!important;',
    '--sat:0px!important;--sar:0px!important;',
    '--sab:0px!important;--sal:0px!important;',
    '--safe-top:0px!important;--safe-right:0px!important;',
    '--safe-bottom:0px!important;--safe-left:0px!important;',
    '}',
    'html,body{overscroll-behavior:none!important;',
    'overscroll-behavior-y:none!important;',
    '-webkit-text-size-adjust:100%!important;}',
    '*{-webkit-tap-highlight-color:transparent!important;}',
    '*:not(input):not(textarea):not([contenteditable="true"])',
    '{-webkit-touch-callout:none!important;}',
    'input,textarea,select,[contenteditable="true"]',
    '{font-size:max(16px,1em)!important;}'
  ].join('');

  function anchor() {
    return document.head || document.documentElement;
  }

  function keyboardVisible() {
    var vv = root.visualViewport;
    return !!vv && vv.height < root.innerHeight * 0.75;
  }

  function tune() {
    if (keyboardVisible()) return;
    var host = anchor();
    if (!host) return;

    var meta = document.querySelector('meta[name="viewport"]');
    if (!meta) {
      meta = document.createElement('meta');
      meta.setAttribute('name', 'viewport');
      host.appendChild(meta);
    }
    // Rewriting the viewport with an identical value still makes WebKit
    // re-evaluate layout, which on a heavy page shows up as a periodic jolt.
    if (meta.getAttribute('content') !== VIEWPORT) {
      meta.setAttribute('content', VIEWPORT);
    }

    var sheet = document.getElementById(SHEET_ID);
    if (!sheet) {
      sheet = document.createElement('style');
      sheet.id = SHEET_ID;
      host.appendChild(sheet);
    }
    if (sheet.textContent !== RULES) sheet.textContent = RULES;
  }

  function retune() {
    root.setTimeout(tune, 180);
    root.setTimeout(tune, 700);
  }

  var stopScale = function (event) { event.preventDefault(); };
  ['gesturestart', 'gesturechange', 'gestureend'].forEach(function (name) {
    document.addEventListener(name, stopScale, { passive: false });
  });
  document.addEventListener('touchmove', function (event) {
    if (event.scale !== undefined && event.scale !== 1) event.preventDefault();
  }, { passive: false });

  var lastTap = 0;
  document.addEventListener('touchend', function (event) {
    var now = Date.now();
    if (now - lastTap <= 300) event.preventDefault();
    lastTap = now;
  }, { passive: false });

  function isField(node) {
    return !!node && !!node.matches &&
      node.matches('input, textarea, select, [contenteditable="true"]');
  }
  document.addEventListener('focusin', function (event) {
    if (!isField(event.target)) return;
    root.setTimeout(function () {
      var active = document.activeElement;
      if (isField(active)) {
        active.scrollIntoView({ behavior: 'auto', block: 'nearest' });
      }
    }, 380);
  }, true);

  ['pushState', 'replaceState'].forEach(function (name) {
    var original = history[name];
    history[name] = function () {
      var result = original.apply(this, arguments);
      retune();
      return result;
    };
  });
  root.addEventListener('popstate', retune);

  tune();
  root.setInterval(tune, 3400);
})();
''';

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reflowTimer?.cancel();
    _postLoadTimer?.cancel();
    _transportSub?.cancel();
    widget.chime.onDestination = null;
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).viewPadding;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        // Back walks the page history; from the first page it does nothing, so
        // the gesture can never drop the player out of the shell.
        if (!didPop && await _browser.canGoBack()) {
          await _browser.goBack();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,
        body: !_frameReady
            ? const ColoredBox(color: Colors.black)
            : Padding(
                // Keeps clear of the notch and the home indicator in both
                // orientations. Uses viewPadding rather than zero so a cold
                // launch does not lose the bottom inset while immersive mode
                // is still settling.
                padding: EdgeInsets.only(
                  top: inset.top,
                  bottom: inset.bottom,
                  left: inset.left,
                  right: inset.right,
                ),
                child: WebViewWidget(controller: _browser),
              ),
      ),
    );
  }
}
