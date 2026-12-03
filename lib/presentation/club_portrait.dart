import 'package:flutter/material.dart' hide Text;
import 'package:flutter_svg/flutter_svg.dart';

class ClubPortrait extends StatelessWidget {
  const ClubPortrait(this.slot, {super.key});

  final int slot;
  static const _portraits = [
    'assets/art/default-player.svg',
    'assets/art/players/curl.svg',
    'assets/art/players/visor.svg',
    'assets/art/players/field-hat.svg',
    'assets/art/players/sweep.svg',
    'assets/art/players/bun.svg',
  ];
  static const _palettes = [
    _PortraitColors(0xffd9f2de, 0xff76b5a4, 0xff327c73, 0xff174c4f),
    _PortraitColors(0xfff8e9d6, 0xffd9ae89, 0xff526782, 0xff303f57),
    _PortraitColors(0xffe5eef8, 0xffa0b9d0, 0xff337f86, 0xff245860),
    _PortraitColors(0xfff0edcf, 0xffbbbf90, 0xff956345, 0xff633e31),
    _PortraitColors(0xffeee8f4, 0xffbcb0cb, 0xff596179, 0xff3f465c),
    _PortraitColors(0xfff8e7df, 0xffd4aa9e, 0xff77576b, 0xff4d3948),
    _PortraitColors(0xffdcefea, 0xff94bdb2, 0xff566d4d, 0xff394e32),
    _PortraitColors(0xffe3ebf2, 0xffa8bbc4, 0xff77554b, 0xff523e38),
  ];

  @override
  Widget build(BuildContext context) {
    final character = slot % _portraits.length;
    final round = slot ~/ _portraits.length;
    final portrait = SvgPicture.asset(
      _portraits[character],
      colorMapper: _palettes[(character + round) % _palettes.length],
      fit: BoxFit.cover,
      excludeFromSemantics: true,
    );
    return (round ~/ _palettes.length).isOdd
        ? Transform.flip(flipX: true, child: portrait)
        : portrait;
  }
}

class _PortraitColors extends ColorMapper {
  const _PortraitColors(this.light, this.dark, this.fabric, this.shade);
  final int light, dark, fabric, shade;

  @override
  Color substitute(String? id, String element, String attribute, Color color) =>
      switch (color.toARGB32()) {
        0xffd9f2de => Color(light),
        0xff76b5a4 => Color(dark),
        0xff327c73 => Color(fabric),
        0xff174c4f => Color(shade),
        _ => color,
      };
}
