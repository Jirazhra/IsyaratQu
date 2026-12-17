import 'package:flutter/material.dart';

class AuthenticatedVideoPreview extends StatelessWidget {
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
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: aspectRatio,
    child: const Center(
      child: Text('Pemutar video tersedia pada aplikasi web.'),
    ),
  );
}
