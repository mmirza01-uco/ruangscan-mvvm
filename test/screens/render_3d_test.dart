// Renders the 3D preview with floor areas above and below the floor, for a visual check. Skipped unless RENDER=1.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/views/widgets/room_3d.dart';

import 'render_screens_test.dart' show loadFonts;

void main() {
  final run = Platform.environment['RENDER'] == '1';

  testWidgets('render 3D floor areas', (tester) async {
    await tester.runAsync(loadFonts);
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    const room = [Pt(0, 0), Pt(6000, 0), Pt(6000, 4000), Pt(0, 4000)];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                for (final d in [300, -200])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Room3DView(
                      corners: room,
                      openings: const [],
                      heightMm: 3000,
                      floorAreas: [
                        FloorArea(points: const [Pt(0, 0), Pt(2500, 0), Pt(2500, 1800), Pt(0, 1800)], deltaMm: d),
                        const FloorArea(points: [Pt(3500, 2500), Pt(6000, 2500), Pt(6000, 4000), Pt(3500, 4000)], deltaMm: 150),
                      ],
                      height: 360,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/b08_3d_lantai.png'));
  }, skip: !run);
}
