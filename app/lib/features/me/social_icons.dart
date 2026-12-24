import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import 'social_paths.dart';

enum SocialNetwork {
  instagram('Instagram', 'https://www.instagram.com/marthasitapp/', 19),
  threads('Threads', 'https://www.threads.com/@marthasitapp', 18),
  facebook('Facebook', 'https://www.facebook.com/marthasitapp', 20),
  youtube('YouTube', 'https://www.youtube.com/@marthasitapp', 20);

  const SocialNetwork(this.label, this.url, this.glyph);

  final String label;
  final String url;

  /// The mark's box inside the 30pt tile.
  final double glyph;

  Path get path => switch (this) {
    instagram => instagramPath(),
    threads => threadsPath(),
    facebook => facebookPath(),
    youtube => youtubePath(),
  };
}

/// A white mark on the network's own color, the size and corners of [IconTile].
class SocialTile extends StatelessWidget {
  const SocialTile(this.network, {super.key});

  final SocialNetwork network;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: IconTile.size,
      height: IconTile.size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        color: switch (network) {
          SocialNetwork.threads => const Color(0xFF000000),
          SocialNetwork.facebook => const Color(0xFF0866FF),
          SocialNetwork.youtube => const Color(0xFFFF0033),
          SocialNetwork.instagram => null,
        },
        gradient: network == SocialNetwork.instagram
            ? const LinearGradient(
                begin: Alignment.bottomLeft,
                end: Alignment.topRight,
                colors: [Color(0xFFFEDA75), Color(0xFFFA7E1E), Color(0xFFD62976), Color(0xFF962FBF), Color(0xFF4F5BD5)],
              )
            : null,
        // The black tile needs an edge on a dark sheet.
        border: dark && network == SocialNetwork.threads ? Border.all(color: const Color(0x40FFFFFF)) : null,
      ),
      child: CustomPaint(size: Size.square(network.glyph), painter: _Glyph(network.path)),
    );
  }
}

/// [path], drawn in white on a square box of [box] units whose top left is
/// (0, [top]).
class _Glyph extends CustomPainter {
  const _Glyph(this.path, {this.box = 24, this.top = 0});

  final Path path;
  final double box;
  final double top;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / box)
      ..translate(0, -top)
      ..drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_Glyph old) => old.path != path;
}

/// The row's tile: a megaphone, drawn, since no release has it in its icon
/// font.
class FollowTile extends StatelessWidget {
  const FollowTile({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: IconTile.size,
    height: IconTile.size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: TileColors.neutral, borderRadius: BorderRadius.circular(7)),
    child: CustomPaint(size: const Size.square(20), painter: _Glyph(campaignPath(), box: 960, top: -960)),
  );
}
