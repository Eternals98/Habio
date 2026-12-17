import 'dart:io';
import 'dart:ui' hide decodeImageFromList;

import 'package:flame/cache.dart';
import 'package:flutter/painting.dart' show decodeImageFromList;
import 'package:flutter_test/flutter_test.dart';
import 'package:per_habit/features/game/components/pet/pet_anim.dart';
import 'package:per_habit/features/game/components/pet/pet_visual.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final pet in ['penguin', 'ducky', 'teddy']) {
    test('$pet muerta se sigue viendo en el último fotograma', () async {
      final path = 'pets/${pet}_full.png';
      final bytes = await File('assets/images/$path').readAsBytes();
      final images = Images()..add(path, await decodeImageFromList(bytes));
      addTearDown(images.clearCache);

      final visual = await PetVisual.createFromPath(
        images: images,
        imagePath: path,
        petSize: 120,
        cols: 16,
        rows: 7,
        idleStep: 1,
        walkStep: 1,
        carryStep: 1,
        landStep: 1,
        hurtStep: 1,
        dizzyStep: 1,
        celebrateStep: 1,
        deadStep: 1,
      );
      final sprite = visual.animations![PetAnim.dead]!.frames.last.sprite;

      final recorder = PictureRecorder();
      sprite.render(Canvas(recorder), size: visual.size);
      final frame = await recorder.endRecording().toImage(120, 120);
      final rgba = (await frame.toByteData())!.buffer.asUint8List();
      var visible = 0;
      for (var i = 3; i < rgba.length; i += 4) {
        if (rgba[i] > 128) visible++;
      }
      // Más que restos sueltos de un dibujo vecino.
      expect(visible / (120 * 120), greaterThan(0.05));
    });
  }
}
