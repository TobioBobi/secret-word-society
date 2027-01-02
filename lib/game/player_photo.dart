import 'dart:convert';
import 'dart:typed_data';
import 'dart:math';

import 'package:image/image.dart' as img;

enum PhotoEffect {
  nose,
  eyes,
  wide,
  swirl,
  alien,
  cheeks,
  grin,
  egghead,
  squashed,
  asymmetric,
  mini,
  mirror,
  jelly,
  fisheye,
  green,
  ice,
  pink,
  mono,
  sepia,
  retro,
  sunset,
  comic,
  sunglasses,
  moustache,
  clown,
  patch,
  crown,
  partyHat,
  catEars,
  bunnyEars,
  flower,
  stars,
  confetti,
  burst,
  pirate,
  astronaut,
  royal,
  discoAlien,
}

/// Every color/poster look has a fixed companion in the same recipe.
/// Random selection chooses complete recipes, never individual filter layers.
extension PhotoRecipe on PhotoEffect {
  bool get hasFilter =>
      index >= PhotoEffect.green.index && index <= PhotoEffect.comic.index ||
      this == PhotoEffect.discoAlien;
  PhotoEffect? get distortion => switch (this) {
    PhotoEffect.green || PhotoEffect.discoAlien => PhotoEffect.alien,
    PhotoEffect.ice => PhotoEffect.eyes,
    PhotoEffect.pink => PhotoEffect.cheeks,
    PhotoEffect.mono => PhotoEffect.fisheye,
    PhotoEffect.comic => PhotoEffect.grin,
    PhotoEffect.nose ||
    PhotoEffect.eyes ||
    PhotoEffect.wide ||
    PhotoEffect.swirl ||
    PhotoEffect.alien ||
    PhotoEffect.cheeks ||
    PhotoEffect.grin ||
    PhotoEffect.egghead ||
    PhotoEffect.squashed ||
    PhotoEffect.asymmetric ||
    PhotoEffect.mini ||
    PhotoEffect.mirror ||
    PhotoEffect.jelly ||
    PhotoEffect.fisheye => this,
    _ => null,
  };
  PhotoEffect? get accessory => switch (this) {
    PhotoEffect.sepia => PhotoEffect.moustache,
    PhotoEffect.retro => PhotoEffect.sunglasses,
    PhotoEffect.sunset => PhotoEffect.partyHat,
    PhotoEffect.discoAlien => PhotoEffect.sunglasses,
    _ => null,
  };
}

/// Drawn once per suggestion, then retained with its rendered image.
final class PhotoVariation {
  const PhotoVariation({this.strength = 1, this.mirrorRight = false});
  factory PhotoVariation.random(Random random) => PhotoVariation(
    strength:
        minimumStrength +
        random.nextDouble() * (maximumStrength - minimumStrength),
    mirrorRight: random.nextBool(),
  );
  static const minimumStrength = .75;
  static const maximumStrength = 1.25;
  final double strength;
  final bool mirrorRight;
}

/// Session-only normalized source and landmark coordinates, in source pixels.
final class PhotoSource {
  const PhotoSource(this.bytes, this.face, this.nose, this.eyes, {this.mouth});
  final Uint8List bytes;
  final List<double> face; // left, top, width, height
  final List<double> nose;
  final List<List<double>> eyes;
  final List<double>? mouth;
  List<double> get mouthCenter => mouth ?? [nose[0], face[1] + face[3] * .76];
}

final class PlayerPhoto {
  const PlayerPhoto(
    this.source,
    this.bytes,
    this.effect, {
    this.variation = const PhotoVariation(),
  });
  Map<String, Object?> snapshot() => {
    'source': base64Encode(source.bytes),
    'face': source.face,
    'nose': source.nose,
    'eyes': source.eyes,
    'mouth': source.mouth,
    'bytes': base64Encode(bytes),
    'effect': effect.name,
    'strength': variation.strength,
    'mirrorRight': variation.mirrorRight,
  };

  factory PlayerPhoto.restore(Map<String, dynamic> data) {
    List<double> coordinates(Object? value) => (value as List).map((v) {
      final coordinate = (v as num).toDouble();
      if (!coordinate.isFinite) throw const FormatException('Invalid landmark');
      return coordinate;
    }).toList();
    final source = PhotoSource(
      base64Decode(data['source'] as String),
      coordinates(data['face']),
      coordinates(data['nose']),
      (data['eyes'] as List).map(coordinates).toList(),
      mouth: data['mouth'] == null ? null : coordinates(data['mouth']),
    );
    final variation = PhotoVariation(
      strength: (data['strength'] as num).toDouble(),
      mirrorRight: data['mirrorRight'] as bool,
    );
    final rendered = base64Decode(data['bytes'] as String);
    if (img.decodeImage(source.bytes) == null ||
        img.decodeImage(rendered) == null ||
        source.face.length != 4 ||
        source.nose.length != 2 ||
        source.eyes.any((eye) => eye.length != 2) ||
        (source.mouth != null && source.mouth!.length != 2) ||
        !variation.strength.isFinite ||
        variation.strength < PhotoVariation.minimumStrength ||
        variation.strength > PhotoVariation.maximumStrength) {
      throw const FormatException('Invalid photo');
    }
    return PlayerPhoto(
      source,
      rendered,
      PhotoEffect.values.byName(data['effect'] as String),
      variation: variation,
    );
  }

  final PhotoSource source;
  final Uint8List bytes;
  final PhotoEffect effect;
  final PhotoVariation variation;
}

class PhotoProblem implements Exception {
  const PhotoProblem(this.code);
  final String code;
}
