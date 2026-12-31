import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vyra/features/home/vyra_animated_streak_flame.dart';

void main() {
  group('VyraAnimatedStreakFlame', () {
    testWidgets('animates smoothly when streakDays > 0 and keeps label stationary', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: VyraAnimatedStreakFlame(
                streakDays: 5,
                width: 70,
                height: 74,
                textSize: 17,
                isDark: true,
              ),
            ),
          ),
        ),
      );

      expect(find.text('5d'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(VyraAnimatedStreakFlame),
          matching: find.byType(RepaintBoundary),
        ),
        findsAtLeastNWidgets(1),
      );
      final initialCenter = tester.getCenter(find.text('5d'));
      await tester.pump(const Duration(milliseconds: 600));
      final laterCenter = tester.getCenter(find.text('5d'));
      expect(laterCenter, equals(initialCenter));
      expect(tester.hasRunningAnimations, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('stays static when streakDays == 0', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: VyraAnimatedStreakFlame(
                streakDays: 0,
                width: 70,
                height: 74,
                textSize: 17,
                isDark: false,
              ),
            ),
          ),
        ),
      );

      expect(find.text('0d'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('respects MediaQuery disableAnimations', (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: VyraAnimatedStreakFlame(
                  streakDays: 7,
                  width: 70,
                  height: 74,
                  textSize: 17,
                  isDark: true,
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('7d'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    });
  });
}
