import 'dart:async';
import 'dart:html' as html;
import 'dart:ui_web' as ui;

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';

import 'media_stream_exception.dart';

class AuthenticatedVideoPreview extends StatefulWidget {
  const AuthenticatedVideoPreview({
    super.key,
    required this.uri,
    required this.headers,
    this.resolveStreamUri,
    this.aspectRatio = 16 / 9,
  });

  final Uri uri;
  final Map<String, String> headers;
  final Future<Uri> Function()? resolveStreamUri;
  final double aspectRatio;

  @override
  State<AuthenticatedVideoPreview> createState() =>
      _AuthenticatedVideoPreviewState();
}

class _AuthenticatedVideoPreviewState extends State<AuthenticatedVideoPreview> {
  static int _nextId = 0;

  late final String _viewType;
  html.VideoElement? _videoElement;
  html.IntersectionObserver? _visibilityObserver;
  Timer? _metadataTimeout;
  String? _error;
  bool _loading = true;
  int _requestRevision = 0;

  @override
  void initState() {
    super.initState();
    _viewType = 'isyaratqu-video-${_nextId++}';
    ui.platformViewRegistry.registerViewFactory(_viewType, (viewId) {
      final video = html.VideoElement()
        ..controls = true
        ..preload = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.objectFit = 'contain';
      video.setAttribute('playsinline', '');
      _videoElement = video;
      video.onLoadedMetadata.listen((_) {
        _metadataTimeout?.cancel();
        if (mounted) setState(() => _loading = false);
      });
      video.onError.listen((_) {
        _metadataTimeout?.cancel();
        if (mounted) {
          setState(() {
            _loading = false;
            _error = 'Video gagal diputar. Periksa koneksi atau coba lagi.';
          });
        }
      });
      _visibilityObserver = html.IntersectionObserver((entries, observer) {
        if (entries.any((entry) => entry.isIntersecting)) {
          observer.disconnect();
          unawaited(_loadVideo(video));
        }
      });
      _visibilityObserver!.observe(video);
      return video;
    });
  }

  @override
  void didUpdateWidget(covariant AuthenticatedVideoPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uri != widget.uri ||
        oldWidget.resolveStreamUri != widget.resolveStreamUri ||
        !mapEquals(oldWidget.headers, widget.headers)) {
      final video = _videoElement;
      if (video != null) unawaited(_loadVideo(video));
    }
  }

  Future<void> _loadVideo(html.VideoElement video) async {
    final requestRevision = ++_requestRevision;
    _metadataTimeout?.cancel();
    if (mounted && (!_loading || _error != null)) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    video.pause();
    video.removeAttribute('src');
    video.load();

    try {
      final resolver = widget.resolveStreamUri;
      final source = resolver == null
          ? widget.uri
          : await resolver().timeout(const Duration(seconds: 25));
      if (!mounted || requestRevision != _requestRevision) return;
      video
        ..preload = 'metadata'
        ..src = source.toString();
      _metadataTimeout = Timer(const Duration(seconds: 25), () {
        if (mounted && requestRevision == _requestRevision) {
          setState(() {
            _loading = false;
            _error =
                'Video terlalu lama dimuat. Periksa koneksi lalu coba lagi.';
          });
        }
      });
      video.load();
    } on MediaStreamException catch (error) {
      if (mounted && requestRevision == _requestRevision) {
        setState(() {
          _loading = false;
          _error = error.userMessage;
        });
      }
    } on Object {
      if (mounted && requestRevision == _requestRevision) {
        setState(() {
          _loading = false;
          _error = 'Video gagal dimuat. Periksa koneksi lalu coba lagi.';
        });
      }
    }
  }

  @override
  void dispose() {
    _requestRevision++;
    _metadataTimeout?.cancel();
    _visibilityObserver?.disconnect();
    _videoElement?.pause();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: AspectRatio(
      aspectRatio: widget.aspectRatio,
      child: Stack(
        children: [
          Positioned.fill(
            child: Semantics(
              label: 'Video materi. Gunakan kontrol untuk memutar, menjeda, mencari durasi, mengatur volume, atau memutar ulang.',
              child: HtmlElementView(viewType: _viewType),
            ),
          ),
          if (_loading)
            const Positioned.fill(
              child: IgnorePointer(
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
          if (_error != null)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.white,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!),
                      TextButton.icon(
                        onPressed: () {
                          final video = _videoElement;
                          if (video != null) unawaited(_loadVideo(video));
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
