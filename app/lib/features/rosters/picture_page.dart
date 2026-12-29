/// What a day's picture and a season's have alike (#320): light, in the
/// app's font, the words as large on every phone.
library;

import 'package:flutter/material.dart';

import '../../core/design/theme.dart';
import '../../core/design/tokens.dart';

/// [builder] on white, given the text style to lay out from. A picture is
/// drawn to be sent: 較大的文字 and 粗體文字 on the phone that makes it do
/// not change it.
class PicturePage extends StatelessWidget {
  const PicturePage({super.key, required this.padding, required this.builder});

  final double padding;
  final Widget Function(BuildContext context, TextStyle body) builder;

  @override
  Widget build(BuildContext context) {
    final theme = buildTheme(Brightness.light);
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling, boldText: false),
      child: Theme(
        data: theme,
        child: Builder(
          builder: (context) {
            final c = AppColors.of(context);
            // AppText has no family of its own: the theme's.
            final body = theme.textTheme.bodyLarge!.merge(AppText.body).copyWith(color: c.label);
            return DefaultTextStyle(
              style: body,
              child: ColoredBox(
                color: c.surface,
                child: Padding(
                  padding: EdgeInsets.all(padding),
                  child: builder(context, body),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
