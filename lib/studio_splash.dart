import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'brand.dart';
import 'reading_theme.dart';

class StudioSplash extends StatelessWidget {
  const StudioSplash({super.key, required this.title, required this.palette});

  final String title;
  final ReadingColors palette;

  static const background = Color(0xff02050e);

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: ColoredBox(
      color: background,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final portrait = constraints.maxHeight >= constraints.maxWidth;
          final tall = constraints.maxHeight > constraints.maxWidth * 16 / 9;
          final orientation = portrait ? 'portrait' : 'landscape';
          final reduceMotion = MediaQuery.disableAnimationsOf(context);
          final image = reduceMotion
              ? 'dixon-$orientation-still.webp'
              : 'dixon-$orientation.webp';
          final markSize = (constraints.maxHeight * .13)
              .clamp(38.0, 84.0)
              .toDouble();
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/splash/$image',
                fit: tall ? BoxFit.fitWidth : BoxFit.cover,
                alignment: tall
                    ? Alignment.bottomCenter
                    : const Alignment(0, .1),
                excludeFromSemantics: true,
                errorBuilder: (context, error, stack) =>
                    const SizedBox.shrink(),
              ),
              SafeArea(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Align(
                      alignment: Alignment(0, portrait ? -.30 : -.62),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            BrandMark(palette: palette, size: markSize),
                            const SizedBox(height: 10),
                            Text(
                              title,
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xffedf5ff),
                                fontSize: 23,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: EdgeInsets.only(bottom: 22),
                        child: Text(
                          'by Dixon Studio',
                          style: TextStyle(
                            color: Color(0xffbdcbe3),
                            fontSize: 12,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
