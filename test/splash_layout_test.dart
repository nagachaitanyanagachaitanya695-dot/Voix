import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voix/core/theme/app_theme.dart';
import 'package:voix/core/widgets/energy_orb.dart';
import 'package:voix/core/widgets/voix_logo.dart';
import 'package:voix/data/repositories/local_store.dart';
import 'package:voix/features/splash/splash_screen.dart';
import 'package:voix/providers/app_providers.dart';

/// The launch animation must stay put.
///
/// The splash once shrank to its content and sat in the top-left corner,
/// except while the full-screen ignition flash was showing, when it jumped to
/// the true centre and back. On a phone that reads as the logo flickering
/// between two places. Every element is checked against the screen's centre
/// on every frame of the sequence, so a jump anywhere in it fails here.
void main() {
  testWidgets('orb and logo stay centred for the whole launch', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer(overrides: [
      localStoreProvider.overrideWithValue(await LocalStore.open()),
      firebaseReadyProvider.overrideWithValue(false),
    ]);
    addTearDown(c.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: VoixTheme.dark(), home: const SplashScreen()),
    ));

    final screenCentre =
        tester.view.physicalSize / tester.view.devicePixelRatio;
    final centreX = screenCentre.width / 2;
    final logoYs = <double>{};
    var checked = 0;

    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      final splash = find.byType(SplashScreen);
      if (splash.evaluate().isEmpty) break;

      for (final orb in find
          .descendant(of: splash, matching: find.byType(EnergyOrb))
          .evaluate()) {
        final at = tester.getCenter(find.byWidget(orb.widget));
        expect(at.dx, moreOrLessEquals(centreX, epsilon: 0.5),
            reason: 'orb off-centre at frame $i');
        expect(at.dy, moreOrLessEquals(screenCentre.height / 2, epsilon: 0.5),
            reason: 'orb off-centre at frame $i');
        checked++;
      }
      final logos =
          find.descendant(of: splash, matching: find.byType(VoixLogo));
      if (logos.evaluate().isNotEmpty) {
        final at = tester.getCenter(logos.first);
        expect(at.dx, moreOrLessEquals(centreX, epsilon: 0.5),
            reason: 'logo off-centre at frame $i');
        logoYs.add(at.dy.roundToDouble());
        checked++;
      }
    }

    expect(checked, greaterThan(20), reason: 'the sequence was not sampled');
    // The column grows as the wordmark and tagline fade in, so the mark may
    // settle by a few pixels — but never jump across the screen.
    final spread = logoYs.reduce((a, b) => a > b ? a : b) -
        logoYs.reduce((a, b) => a < b ? a : b);
    expect(spread, lessThan(8), reason: 'logo moved vertically: $logoYs');
  });
}
