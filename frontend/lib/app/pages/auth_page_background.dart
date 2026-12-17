import 'package:flutter/material.dart';

import '../../core/theme/app_gradients.dart';

class AuthPageBackground extends StatelessWidget {
  const AuthPageBackground({
    super.key,
    required this.child,
    this.showLandscape = false,
  });

  final Widget child;
  final bool showLandscape;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 1024;
        return Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(gradient: AppGradients.authBackground),
            ),
            if (isDesktop) _AuthDecorations(size: constraints.biggest),
            if (isDesktop && showLandscape)
              _AuthLandscape(
                width: constraints.maxWidth,
                height: constraints.maxHeight,
              ),
            child,
          ],
        );
      },
    );
  }
}

class _AuthDecorations extends StatelessWidget {
  const _AuthDecorations({required this.size});

  final Size size;

  @override
  Widget build(BuildContext context) {
    final cropWidth = size.height * (275 / 900);
    final cropHeight = size.height * (650 / 900);

    return Positioned(
      top: 0,
      left: 0,
      width: cropWidth,
      height: cropHeight,
      child: IgnorePointer(
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Colors.white, Colors.white, Colors.transparent],
            stops: [0, 0.72, 1],
          ).createShader(bounds),
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: size.width,
              maxWidth: size.width,
              minHeight: size.height,
              maxHeight: size.height,
              child: Image.asset(
                'assets/character/ikon/Aksen dekoratif · IsyaratQu.jpg',
                width: size.width,
                height: size.height,
                fit: BoxFit.fill,
                alignment: Alignment.topLeft,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthLandscape extends StatelessWidget {
  const _AuthLandscape({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final imageHeight = width * (79 / 848);

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: imageHeight,
      child: IgnorePointer(
        child: Image.asset(
          'assets/character/ikon/Aventura · buku di taman.png',
          width: width,
          height: imageHeight,
          fit: BoxFit.fitWidth,
          alignment: Alignment.bottomCenter,
        ),
      ),
    );
  }
}
