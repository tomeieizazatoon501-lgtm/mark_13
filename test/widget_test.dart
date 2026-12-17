import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/flood_escape_stage.dart';
import 'package:flutter_application_1/game_tutorial.dart';
import 'package:flutter_application_1/animated_gif.dart';
import 'package:flutter_application_1/news_intro.dart';
import 'package:flutter_application_1/runner_demo.dart';
import 'package:flutter_application_1/day1_screen.dart';
import 'package:flutter_application_1/player_sprite.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('new menu keeps the old minigame menu available', (tester) async {
    await tester.pumpWidget(const EscapeApp());
    await tester.pumpAndSettle();

    expect(find.text('7 Days\nSurvival'), findsOneWidget);
    expect(find.byKey(const Key('play-button')), findsOneWidget);
    expect(
      tester
          .widget<ExpansionTile>(find.byKey(const Key('legacy-menu-expansion')))
          .initiallyExpanded,
      isFalse,
    );
    await tester.tap(find.byKey(const Key('legacy-menu-expansion')));
    await tester.pumpAndSettle();
    final oldMenuButton = find.byKey(const Key('open-legacy-menu-button'));
    await tester.ensureVisible(oldMenuButton);
    await tester.tap(oldMenuButton);
    await tester.pumpAndSettle();

    _expectLegacyMenu(tester);
    await tester.tap(find.byKey(const Key('legacy-menu-back-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('play-button')), findsOneWidget);
  });

  testWidgets('news intro advances through all lines before day one', (
    tester,
  ) async {
    await tester.pumpWidget(const EscapeApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('play-button')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));

    const dialogue = [
      'ด่วน! ศูนย์เตือนภัยตรวจพบความแปรปรวนของสภาพอากาศขั้นรุนแรงต่อเนื่อง 7 วันเต็ม ทั้งแผ่นดินไหว ฟ้าผ่า น้ำท่วม และไฟไหม้',
      'ขอให้ประชาชนอยู่แต่ในบ้าน ใช้ช่วงกลางวันเก็บไม้และหินมาซ่อมแซมบ้าน ก่อนภัยพิบัติจะถล่มในทุกๆ คืน!',
      'เดี๋ยวก่อน... สัญญาณประหลาดนี้ถูกส่งมาจากศูนย์วิจัยทางทิศเหนือ บริษัททดลองกำลังทำอะไร—',
    ];
    expect(find.text(dialogue.first), findsOneWidget);
    expect(find.byKey(const Key('start-day-one-button')), findsNothing);

    for (var index = 1; index < dialogue.length; index++) {
      await tester.tap(find.byKey(const Key('news-dialogue-tap-area')));
      await tester.pump(const Duration(seconds: 5));
      expect(find.text(dialogue[index]), findsOneWidget);
    }

    expect(find.byKey(const Key('start-day-one-button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('start-day-one-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(GameTutorialPage), findsOneWidget);
    expect(find.text('คู่มือเอาชีวิตรอด'), findsOneWidget);
    expect(find.text('เก็บของและซ่อมบ้าน'), findsOneWidget);
    expect(find.textContaining('พยากรณ์'), findsNothing);
    expect(find.text('น้ำท่วม'), findsNothing);
    expect(find.text('ไฟไหม้บ้าน'), findsNothing);
    await tester.tap(find.byKey(const Key('tutorial-start-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(Day1Screen), findsOneWidget);
    expect(find.text('ประกาศเตือนภัยวันที่ 1'), findsOneWidget);
  });

  testWidgets('tutorial fits portrait and landscape screens', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in [
      const Size(390, 844),
      const Size(844, 390),
      const Size(2200, 1400),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(home: GameTutorialPage(onStart: () {})),
      );
      await tester.pump();
      expect(find.byKey(const Key('tutorial-start-button')), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('day one top-down map supports portrait and landscape', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in [
      const Size(390, 844),
      const Size(844, 390),
      const Size(2200, 1600),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(home: Day1Screen(key: ValueKey(size))),
      );
      await tester.pump();

      final backgroundImage = tester.widget<Image>(
        find.byKey(const Key('day1-background-image')),
      );
      expect(
        backgroundImage.image,
        isA<AssetImage>().having(
          (image) => image.assetName,
          'assetName',
          'assets/images/Gemini_Generated_Image_65ad9472da8d8dfa.jpeg',
        ),
      );
      expect(backgroundImage.fit, BoxFit.cover);
      expect(backgroundImage.filterQuality, FilterQuality.none);
      expect(
        tester.getSize(find.byKey(const Key('day1-background-image'))),
        tester.getSize(find.byType(Scaffold)),
      );
      expect(
        find.ancestor(
          of: find.byKey(const Key('day1-background-image')),
          matching: find.byType(IgnorePointer),
        ),
        findsWidgets,
      );
      expect(find.byKey(const Key('day1-acknowledge-button')), findsOneWidget);
      expect(find.text('ของที่ต้องหา'), findsOneWidget);
      expect(find.text('เตรียมจุดหลบภัย'), findsOneWidget);
      expect(find.byKey(const Key('day1-furniture-models')), findsNothing);
      expect(find.byKey(const Key('day1-grass-sway-layer')), findsNothing);
      expect(find.byKey(const Key('day1-object-tree-1')), findsNothing);
      expect(find.byKey(const Key('day1-object-rock-1')), findsNothing);
      expect(find.byKey(const Key('day1-status-bar')), findsNothing);
      expect(find.byKey(const Key('day1-health-bar')), findsNothing);
      expect(find.textContaining('%'), findsNothing);
      expect(tester.takeException(), isNull);

      final acknowledgeButton = find.byKey(
        const Key('day1-acknowledge-button'),
      );
      await tester.ensureVisible(acknowledgeButton);
      await tester.tap(acknowledgeButton);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key('day1-background-image')), findsNothing);
      expect(find.byKey(const Key('day1-status-bar')), findsOneWidget);
      expect(find.byKey(const Key('day1-health-bar')), findsNothing);
      expect(find.textContaining('%'), findsNothing);
      expect(find.byKey(const Key('day1-furniture-models')), findsOneWidget);
      expect(find.byKey(const Key('day1-virtual-joystick')), findsOneWidget);
      final scene = tester.getRect(find.byKey(const Key('day1-topdown-scene')));
      final outerDarkness = find.byKey(
        const Key('day1-camera-map-outer-darkness'),
      );
      expect(
        tester.widget<ColoredBox>(outerDarkness).color,
        const Color(0xFF000000),
      );
      expect(tester.getSize(outerDarkness), scene.size);
      final player = tester.getRect(find.byKey(const Key('day1-player')));
      expect(player.center.dx, closeTo(scene.center.dx, 1));
      expect(player.center.dy, closeTo(scene.center.dy, 1));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('daily quest card shows the current day objective', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cases = <(SurvivalDayScreen, List<String>)>[
      (const Day1Screen(), ['ไม้ 0/3', 'โต๊ะ 0/1', 'หลบภัย 0/1']),
      (const Day2Screen(), ['ไม้ 0/3', 'ซ่อมบ้าน 0/1']),
      (const Day3Screen(), ['หิน 0/3', 'กำแพง 0/3']),
      (
        const Day4Screen(),
        ['ไม้ 0/3', 'หิน 0/3', 'กันไฟ 0/2', 'น้ำ 0/1', 'ดับไฟ 0/3'],
      ),
      (const Day5Screen(), ['ไม้ 0/3', 'ซ่อมผนัง 0/1', 'หลบภัย 0/1']),
      (
        const Day6Screen(),
        ['หิน 0/3', 'ซ่อมกำแพง 0/1', 'เบาะแส 0/1', 'น้ำ 0/1', 'ดับไฟ 0/2'],
      ),
      (const Day7Screen(), ['ไม่ต้องเก็บ', 'สวิตช์ 0/1']),
    ];

    for (final (screen, questItems) in cases) {
      await tester.pumpWidget(MaterialApp(home: screen));
      await tester.pump();
      await tester.tap(
        find.byKey(Key('day${screen.currentDay}-acknowledge-button')),
      );
      await tester.pump(const Duration(milliseconds: 50));

      final card = find.byKey(Key('day${screen.currentDay}-daily-quest'));
      expect(find.text('เควสวันนี้'), findsOneWidget);
      for (final item in questItems) {
        expect(
          find.text(item),
          findsOneWidget,
          reason: 'Day ${screen.currentDay}',
        );
      }
      expect(card, findsOneWidget);

      if (screen.currentDay == 1) {
        final sceneRect = tester.getRect(
          find.byKey(const Key('day1-topdown-scene')),
        );
        final statusRect = tester.getRect(
          find.byKey(const Key('day1-status-bar')),
        );
        final cardRect = tester.getRect(card);
        expect(cardRect.top, greaterThanOrEqualTo(statusRect.bottom));
        expect(cardRect.right, closeTo(sceneRect.right - 12, 0.1));
      }
      expect(
        tester.takeException(),
        isNull,
        reason: 'Day ${screen.currentDay}',
      );
    }
  });

  testWidgets('daily quest progress uses collected resources and marks goals', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: SurvivalDayScreen(currentDay: 1, initialWood: 3)),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('day1-acknowledge-button')));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('ไม้ 0/3'), findsOneWidget);
    final preparation = tester.widget<Text>(
      find.byKey(const Key('day1-daily-quest-preparation-wood')),
    );
    expect(preparation.style?.decoration, TextDecoration.none);

    final table = find.byKey(const Key('day1-object-table'));
    final hold = await tester.startGesture(tester.getCenter(table));
    await tester.pump(const Duration(seconds: 2));
    await hold.up();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('โต๊ะ 1/1'), findsOneWidget);
    final completedTableQuest = tester.widget<Text>(
      find.byKey(const Key('day1-daily-quest-action-table')),
    );
    expect(completedTableQuest.style?.decoration, TextDecoration.lineThrough);
    expect(completedTableQuest.style?.color, const Color(0xFF9BAAA3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('day one camera transitions through the house doorway', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: Day1Screen()));
    await tester.pump();
    await tester.tap(find.byKey(const Key('day1-acknowledge-button')));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('day1-camera-inside-house')), findsOneWidget);

    final joystick = find.byKey(const Key('day1-virtual-joystick'));
    final moveToDoor = await tester.startGesture(tester.getCenter(joystick));
    await moveToDoor.moveBy(const Offset(70, 0));
    await tester.pump(const Duration(milliseconds: 1100));
    await moveToDoor.up();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('day1-camera-inside-house')), findsOneWidget);

    final exitGesture = await tester.startGesture(tester.getCenter(joystick));
    await exitGesture.moveBy(const Offset(0, 70));
    await tester.pump(const Duration(seconds: 2));
    await exitGesture.up();
    await tester.pump(const Duration(milliseconds: 800));

    expect(find.byKey(const Key('day1-camera-outside-house')), findsOneWidget);
    expect(find.byKey(const Key('day1-exterior-house-sprite')), findsOneWidget);
    expect(find.byKey(const Key('day1-furniture-models')), findsNothing);
    expect(find.byKey(const Key('day1-furniture-bed')), findsNothing);
    expect(find.byKey(const Key('day1-furniture-wardrobe')), findsNothing);
    expect(find.byKey(const Key('day1-object-table')), findsNothing);
    expect(find.byKey(const Key('day1-object-radio')), findsNothing);

    final enterGesture = await tester.startGesture(tester.getCenter(joystick));
    await enterGesture.moveBy(const Offset(0, -70));
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.byKey(const Key('day1-camera-outside-house')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    await enterGesture.up();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byKey(const Key('day1-camera-inside-house')), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('day1-camera-inside-house')), findsOneWidget);
    expect(find.byKey(const Key('day1-furniture-models')), findsOneWidget);
    expect(find.byKey(const Key('day1-furniture-bed')), findsOneWidget);
    expect(find.byKey(const Key('day1-furniture-wardrobe')), findsOneWidget);
    expect(find.byKey(const Key('day1-object-table')), findsOneWidget);
    expect(find.byKey(const Key('day1-object-radio')), findsOneWidget);
    expect(
      find.byKey(const Key('day1-outside-house-darkness')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('day one room renders furniture models and interactions', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: Day1Screen()));
    await tester.pump();
    await tester.tap(find.byKey(const Key('day1-acknowledge-button')));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('day1-furniture-models')), findsOneWidget);
    expect(find.byKey(const Key('day1-furniture-bed')), findsOneWidget);
    expect(find.byKey(const Key('day1-furniture-wardrobe')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('day one table interaction requires a two-second hold', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: Day1Screen()));
    await tester.pump();
    await tester.tap(find.byKey(const Key('day1-acknowledge-button')));
    await tester.pump(const Duration(milliseconds: 50));

    final table = find.byKey(const Key('day1-object-table'));
    final hold = await tester.startGesture(tester.getCenter(table));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('day1-interaction-progress')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.text('ต้องใช้ไม้ 3 ชิ้นเพื่อเสริมโต๊ะอาหาร'), findsOneWidget);
    await hold.up();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'hiding hides the player, blocks movement, and restores position',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: SurvivalDayScreen(currentDay: 1, initialWood: 3),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('day1-acknowledge-button')));
      await tester.pump(const Duration(milliseconds: 50));
      final table = find.byKey(const Key('day1-object-table'));
      final repairHold = await tester.startGesture(tester.getCenter(table));
      await tester.pump(const Duration(seconds: 2));
      await repairHold.up();
      await tester.pump();
      expect(
        find.text('สำเร็จ! โต๊ะกลายเป็นจุดหลบภัยเสริมความแข็งแรง'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 60));
      expect(find.text('DAY 1/7 · กลางคืน'), findsOneWidget);

      final initialTablePlayerOffset =
          tester.getCenter(table) -
          tester.getCenter(find.byKey(const Key('day1-player')));
      final shelterHold = await tester.startGesture(tester.getCenter(table));
      await tester.pump(const Duration(seconds: 2));
      await shelterHold.up();
      await tester.pump();

      expect(find.byKey(const Key('day1-hiding-message')), findsOneWidget);
      expect(find.byKey(const Key('day1-player')), findsNothing);
      expect(find.byKey(const Key('day1-virtual-joystick')), findsNothing);

      final exitHidingTarget = find.byKey(const Key('day1-exit-hiding-target'));
      await tester.tap(exitHidingTarget);
      await tester.pump();
      expect(find.byKey(const Key('day1-hiding-message')), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 500));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyS);
      await tester.pump(const Duration(seconds: 1));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyS);
      await tester.pump();
      expect(find.byKey(const Key('day1-player')), findsNothing);
      expect(find.text('หลบภัย 1/1'), findsOneWidget);

      await tester.tap(exitHidingTarget);
      await tester.pump();
      expect(find.byKey(const Key('day1-hiding-message')), findsNothing);
      expect(find.byKey(const Key('day1-player')), findsOneWidget);
      final restoredTablePlayerOffset =
          tester.getCenter(table) -
          tester.getCenter(find.byKey(const Key('day1-player')));
      expect(
        (restoredTablePlayerOffset - initialTablePlayerOffset).distance,
        lessThan(1),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('day one uses a 60-second day and 25-second earthquake night', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: SurvivalDayScreen(currentDay: 1, initialWood: 3)),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('day1-acknowledge-button')));
    await tester.pump(const Duration(milliseconds: 50));
    final table = find.byKey(const Key('day1-object-table'));
    final repairHold = await tester.startGesture(tester.getCenter(table));
    await tester.pump(const Duration(seconds: 2));
    await repairHold.up();
    await tester.pump();

    await tester.pump(const Duration(seconds: 57));
    expect(find.text('DAY 1/7 · กลางวัน'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('DAY 1/7 · กลางคืน'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint &&
            widget.painter?.runtimeType.toString() ==
                '_FallingRockSpritePainter',
      ),
      findsWidgets,
    );

    final shelterHold = await tester.startGesture(tester.getCenter(table));
    await tester.pump(const Duration(seconds: 2));
    await shelterHold.up();
    await tester.pump(const Duration(seconds: 21));
    expect(find.text('DAY 1/7 · กลางคืน'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1100));

    expect(find.text('จบวันที่ 1'), findsOneWidget);
    expect(find.textContaining('HP คงเหลือ'), findsOneWidget);
    expect(find.textContaining('บ้านพังจากอาฟเตอร์ช็อก'), findsOneWidget);

    await tester.tap(find.byKey(const Key('day1-enter-day-two-button')));
    await tester.pumpAndSettle();
    expect(find.byType(Day2Screen), findsOneWidget);
    expect(find.text('ประกาศเตือนภัยวันที่ 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an unrepaired day-one table blocks hiding and causes death', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: Day1Screen()));
    await tester.pump();
    await tester.tap(find.byKey(const Key('day1-acknowledge-button')));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(seconds: 60));
    expect(find.text('DAY 1/7 · กลางคืน'), findsOneWidget);

    await tester.tap(find.byKey(const Key('day1-object-table')));
    await tester.pump();
    expect(find.text('ต้องซ่อมโต๊ะก่อน จึงจะแอบได้'), findsOneWidget);
    expect(find.byKey(const Key('day1-hiding-message')), findsNothing);

    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const Key('day1-damage-vignette')), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(find.byKey(const Key('day1-damage-vignette')), findsOneWidget);
    await tester.pump(const Duration(seconds: 18));
    expect(find.text('Game Over'), findsOneWidget);
    expect(find.byKey(const Key('day1-restart-button')), findsOneWidget);
    expect(find.byKey(const Key('day1-damage-vignette')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('day two radio warning precedes unrepaired super lightning', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: Day2Screen()));
    await tester.pump();

    expect(find.text('ประกาศเตือนภัยวันที่ 2'), findsOneWidget);
    expect(find.text('ของที่ต้องหา'), findsOneWidget);
    expect(find.text('ซ่อมบ้านตรงไหนและอย่างไร'), findsOneWidget);
    expect(find.textContaining('ประตูด้านใต้'), findsOneWidget);
    expect(find.textContaining('ด้านขวาของบ้าน'), findsOneWidget);
    await tester.tap(find.byKey(const Key('day2-acknowledge-button')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('DAY 2/7 · กลางวัน'), findsOneWidget);

    await tester.pump(const Duration(seconds: 39));
    expect(find.text('DAY 2/7 · กลางวัน'), findsOneWidget);
    expect(find.textContaining('วิทยุฉุกเฉิน: อีก 10 วินาที'), findsNothing);
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('DAY 2/7 · กลางวัน'), findsOneWidget);
    expect(find.textContaining('วิทยุฉุกเฉิน: อีก 10 วินาที'), findsOneWidget);

    await tester.pump(const Duration(seconds: 9));
    expect(find.text('DAY 2/7 · กลางวัน'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 950));
    expect(
      find.byKey(const Key('day2-super-lightning-strike')),
      findsOneWidget,
    );
    expect(find.text('Game Over'), findsNothing);
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Game Over'), findsOneWidget);
    expect(find.byKey(const Key('day2-restart-button')), findsOneWidget);
    expect(
      find.textContaining('สายฟ้าลูกใหญ่ถล่ม! ซ่อมบ้านไม่ทันก่อนหมดวัน'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('day2-restart-button')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('ประกาศเตือนภัยวันที่ 2'), findsOneWidget);
    expect(find.text('Game Over'), findsNothing);
    await tester.tap(find.byKey(const Key('day2-acknowledge-button')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('DAY 2/7 · กลางวัน'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('secret skip is revealed by holding the day indicator', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: Day2Screen()));
    await tester.pump();

    final trigger = find.byKey(const Key('day2-secret-skip-trigger'));
    await tester.longPress(trigger);
    await tester.pump();
    expect(find.byKey(const Key('day2-secret-skip-button')), findsNothing);

    await tester.tap(find.byKey(const Key('day2-acknowledge-button')));
    await tester.pump(const Duration(milliseconds: 50));
    final skipButton = find.byKey(const Key('day2-secret-skip-button'));
    expect(skipButton, findsOneWidget);
    await tester.tap(skipButton);
    await tester.pump();

    expect(find.text('จบวันที่ 2'), findsOneWidget);
    await tester.tap(find.byKey(const Key('day2-enter-day-three-button')));
    await tester.pumpAndSettle();
    expect(find.byType(Day3Screen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('day two repairs the house with three wood and tracks pickups', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: SurvivalDayScreen(currentDay: 2, initialWood: 2)),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('day2-acknowledge-button')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('ไม้ 0/3'), findsOneWidget);

    Future<void> moveWithStick(Offset delta, Duration duration) async {
      final joystick = find.byKey(const Key('day1-virtual-joystick'));
      final gesture = await tester.startGesture(tester.getCenter(joystick));
      await gesture.moveBy(delta);
      await tester.pump(duration);
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 50));
    }

    await moveWithStick(
      const Offset(70, 0),
      const Duration(milliseconds: 1100),
    );
    await moveWithStick(const Offset(0, 70), const Duration(seconds: 2));
    expect(find.byKey(const Key('day2-camera-outside-house')), findsOneWidget);

    await moveWithStick(
      const Offset(-70, 0),
      const Duration(milliseconds: 4800),
    );
    await tester.pump(const Duration(seconds: 1));
    final tree = find.byKey(const Key('day2-object-tree-2'));
    final woodHold = await tester.startGesture(tester.getCenter(tree));
    await tester.pump(const Duration(milliseconds: 2100));
    await woodHold.up();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('เก็บไม้ได้ 1 ชิ้น'), findsOneWidget);
    expect(find.text('ไม้ 1/3'), findsOneWidget);

    await moveWithStick(
      const Offset(70, 0),
      const Duration(milliseconds: 6500),
    );
    await moveWithStick(
      const Offset(0, -70),
      const Duration(milliseconds: 2500),
    );
    final repair = find.byKey(const Key('day2-object-house-repair'));
    final repairHold = await tester.startGesture(tester.getCenter(repair));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('day1-interaction-progress')), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await repairHold.up();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('ซ่อมจุดที่บ้านพังสำเร็จ'), findsOneWidget);
    expect(repair, findsNothing);
    expect(find.text('ไม้ 1/3'), findsOneWidget);

    await moveWithStick(const Offset(0, 70), const Duration(seconds: 2));
    await moveWithStick(const Offset(-70, 0), const Duration(seconds: 2));
    await moveWithStick(const Offset(0, -70), const Duration(seconds: 2));
    expect(find.byKey(const Key('day2-camera-inside-house')), findsOneWidget);
    for (
      var tick = 0;
      tick < 300 && find.text('DAY 2/7 · กลางวัน').evaluate().isNotEmpty;
      tick++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('DAY 2/7 · กลางคืน'), findsOneWidget);
    expect(find.byKey(const Key('day2-lightning-zone-0')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.byKey(const Key('day2-lightning-bolt-0')), findsOneWidget);
    expect(find.byKey(const Key('day2-lightning-flash')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('day three builds a stone wall and survives the flood', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: Day3Screen()));
    await tester.pump();

    expect(find.text('ประกาศเตือนภัยวันที่ 3'), findsOneWidget);
    expect(
      find.text(
        'หิน 3 ก้อนจากก้อนหินนอกบ้าน แตะค้างที่หิน 2 วินาทีต่อลูก ได้หิน 1 ก้อน',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('สร้างกำแพงตรงไหนและอย่างไร'), findsOneWidget);
    expect(find.textContaining('อยู่ในบ้านหลังกำแพง'), findsOneWidget);
    final acknowledge = find.byKey(const Key('day3-acknowledge-button'));
    await tester.ensureVisible(acknowledge);
    await tester.tap(acknowledge);
    await tester.pump(const Duration(milliseconds: 50));

    Future<void> moveWithStick(Offset delta, Duration duration) async {
      final joystick = find.byKey(const Key('day1-virtual-joystick'));
      final gesture = await tester.startGesture(tester.getCenter(joystick));
      await gesture.moveBy(delta);
      await tester.pump(duration);
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 50));
    }

    Future<void> holdObject(String id) async {
      final object = find.byKey(Key('day3-object-$id'));
      expect(
        (tester.getCenter(object) -
                tester.getCenter(find.byKey(const Key('day1-player'))))
            .distance,
        lessThan(105),
      );
      expect(tester.widget<Listener>(object).onPointerDown, isNotNull);
      final hold = await tester.startGesture(tester.getCenter(object));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('เข้าใกล้วัตถุก่อน จึงจะโต้ตอบได้'), findsNothing);
      expect(
        find.byKey(const Key('day1-interaction-progress')),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 2100));
      await hold.up();
      await tester.pump(const Duration(milliseconds: 50));
    }

    await moveWithStick(
      const Offset(70, 0),
      const Duration(milliseconds: 1100),
    );
    await moveWithStick(const Offset(0, 70), const Duration(seconds: 2));
    expect(find.byKey(const Key('day3-camera-outside-house')), findsOneWidget);

    await moveWithStick(const Offset(-70, 0), const Duration(seconds: 2));
    final firstRock = find.byKey(const Key('day3-object-rock-1'));
    expect(
      (tester.getCenter(firstRock) -
              tester.getCenter(find.byKey(const Key('day1-player'))))
          .distance,
      lessThan(105),
    );
    await holdObject('rock-1');
    expect(find.text('เก็บหินได้ 1 ก้อน'), findsOneWidget);
    await moveWithStick(const Offset(70, 0), const Duration(seconds: 4));
    await holdObject('rock-2');
    expect(find.text('เก็บหินได้ 1 ก้อน'), findsOneWidget);
    await moveWithStick(
      const Offset(70, 0),
      const Duration(milliseconds: 2200),
    );
    await moveWithStick(
      const Offset(0, -70),
      const Duration(milliseconds: 3600),
    );
    await holdObject('rock-3');
    expect(find.text('เก็บหินได้ 1 ก้อน'), findsOneWidget);
    await moveWithStick(
      const Offset(-70, 0),
      const Duration(milliseconds: 3200),
    );
    await moveWithStick(
      const Offset(0, 70),
      const Duration(milliseconds: 3100),
    );
    expect(find.byKey(const Key('day3-camera-outside-house')), findsOneWidget);
    await holdObject('stone-wall-build');
    expect(find.text('กำแพงหิน 1/3 · แตะค้าง'), findsOneWidget);
    await holdObject('stone-wall-build');
    expect(find.text('กำแพงหิน 2/3 · แตะค้าง'), findsOneWidget);
    await holdObject('stone-wall-build');
    expect(find.byKey(const Key('day3-object-stone-wall-build')), findsNothing);
    await moveWithStick(
      const Offset(-70, 0),
      const Duration(milliseconds: 1500),
    );
    await moveWithStick(const Offset(0, -70), const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('day3-camera-inside-house')), findsOneWidget);

    for (
      var second = 0;
      second < 30 && find.text('DAY 3/7 · กลางวัน').evaluate().isNotEmpty;
      second++
    ) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('DAY 3/7 · กลางคืน'), findsOneWidget);
    final floodBackground = find.byKey(const Key('day3-flood-water'));
    expect(floodBackground, findsOneWidget);
    final rainOverlay = find.byKey(const Key('day3-rain-overlay'));
    expect(rainOverlay, findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('day1-camera-map')),
        matching: rainOverlay,
      ),
      findsOneWidget,
    );
    final mapSize = tester.getSize(floodBackground);
    final viewportSize = tester.getSize(
      find.byKey(const Key('day1-topdown-scene')),
    );
    expect(mapSize.width, greaterThan(viewportSize.width));
    expect(mapSize.height, greaterThan(viewportSize.height));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('day1-health-bar')), findsNothing);
    expect(find.textContaining('%'), findsNothing);
    expect(find.textContaining('HP คงเหลือ 100%'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('day three flood causes game over without a stone wall', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: Day3Screen()));
    await tester.pump();
    final acknowledge = find.byKey(const Key('day3-acknowledge-button'));
    await tester.ensureVisible(acknowledge);
    await tester.tap(acknowledge);
    await tester.pump(const Duration(milliseconds: 50));
    for (
      var second = 0;
      second < 50 && find.text('DAY 3/7 · กลางวัน').evaluate().isNotEmpty;
      second++
    ) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('DAY 3/7 · กลางคืน'), findsOneWidget);
    expect(find.byKey(const Key('day3-flood-water')), findsOneWidget);
    expect(find.byKey(const Key('day3-rain-overlay')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('day1-health-bar')), findsNothing);
    expect(find.textContaining('%'), findsNothing);

    final joystick = find.byKey(const Key('day1-virtual-joystick'));
    final moveGesture = await tester.startGesture(tester.getCenter(joystick));
    await moveGesture.moveBy(const Offset(70, 0));
    await tester.pump(const Duration(milliseconds: 1200));
    await moveGesture.up();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.textContaining('%'), findsNothing);
    await tester.pump(const Duration(seconds: 13));

    expect(find.text('Game Over'), findsOneWidget);
    expect(find.byKey(const Key('day3-restart-button')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('day four briefing and fire spots are available', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Day4Screen()));
    await tester.pump();

    expect(find.text('ประกาศเตือนภัยวันที่ 4'), findsOneWidget);
    expect(find.textContaining('ไม้ 3 ชิ้นและหิน 3 ก้อนสำรอง'), findsOneWidget);
    expect(find.textContaining('เตรียมน้ำดับไฟตรงไหน'), findsOneWidget);
    expect(find.textContaining('ดับไฟตอนกลางคืน'), findsOneWidget);
    final acknowledge = find.byKey(const Key('day4-acknowledge-button'));
    await tester.ensureVisible(acknowledge);
    await tester.tap(acknowledge);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('DAY 4/7 · กลางวัน'), findsOneWidget);

    await tester.pump(const Duration(seconds: 39));
    expect(find.text('DAY 4/7 · กลางวัน'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('DAY 4/7 · กลางคืน'), findsOneWidget);
    expect(find.text('ดับไฟ 0/3'), findsOneWidget);
    expect(find.byKey(const Key('day4-object-fire-1')), findsOneWidget);
    expect(find.byKey(const Key('day4-object-fire-2')), findsOneWidget);
    expect(find.byKey(const Key('day4-object-fire-3')), findsOneWidget);
    expect(find.byKey(const Key('day4-fire-fire-1')), findsOneWidget);
    expect(find.byKey(const Key('day4-fire-fire-2')), findsOneWidget);
    expect(find.byKey(const Key('day4-fire-fire-3')), findsOneWidget);

    Future<void> moveWithStick(Offset delta, Duration duration) async {
      final joystick = find.byKey(const Key('day1-virtual-joystick'));
      final gesture = await tester.startGesture(tester.getCenter(joystick));
      await gesture.moveBy(delta);
      await tester.pump(duration);
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 50));
    }

    await moveWithStick(
      const Offset(70, 0),
      const Duration(milliseconds: 1100),
    );
    await moveWithStick(
      const Offset(0, -70),
      const Duration(milliseconds: 1100),
    );
    final fire = find.byKey(const Key('day4-object-fire-2'));
    expect(
      (tester.getCenter(fire) -
              tester.getCenter(find.byKey(const Key('day1-player'))))
          .distance,
      lessThan(105),
    );
    final fireHold = await tester.startGesture(tester.getCenter(fire));
    await tester.pump(const Duration(milliseconds: 2100));
    await fireHold.up();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('ต้องไปตักน้ำที่บ่อน้ำก่อน'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('day four well appears outside and uses a custom water shape', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: Day4Screen()));
    await tester.pump();
    final acknowledge = find.byKey(const Key('day4-acknowledge-button'));
    await tester.ensureVisible(acknowledge);
    await tester.tap(acknowledge);
    await tester.pump(const Duration(milliseconds: 50));

    Future<void> moveWithStick(Offset delta, Duration duration) async {
      final joystick = find.byKey(const Key('day1-virtual-joystick'));
      final gesture = await tester.startGesture(tester.getCenter(joystick));
      await gesture.moveBy(delta);
      await tester.pump(duration);
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 50));
    }

    await moveWithStick(
      const Offset(70, 0),
      const Duration(milliseconds: 1100),
    );
    await moveWithStick(const Offset(0, 70), const Duration(seconds: 2));
    expect(find.byKey(const Key('day4-camera-outside-house')), findsOneWidget);
    expect(find.byKey(const Key('day4-object-well')), findsOneWidget);
    expect(find.byKey(const Key('day4-well-well')), findsOneWidget);
    expect(tester.getSize(find.byKey(const Key('day4-well-well'))).width, 116);
    final wellCenter = tester.getCenter(
      find.byKey(const Key('day4-object-well')),
    );
    final treeCenter = tester.getCenter(
      find.byKey(const Key('day4-object-tree-4')),
    );
    expect((wellCenter - treeCenter).distance, greaterThan(120));
    expect(tester.takeException(), isNull);
  });

  testWidgets('day four uses three wood and three stone to prepare the house', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Day4Screen(initialWood: 3, initialStone: 3)),
    );
    await tester.pump();
    final acknowledge = find.byKey(const Key('day4-acknowledge-button'));
    await tester.ensureVisible(acknowledge);
    await tester.tap(acknowledge);
    await tester.pump(const Duration(milliseconds: 50));

    Future<void> moveWithStick(Offset delta, Duration duration) async {
      final joystick = find.byKey(const Key('day1-virtual-joystick'));
      final gesture = await tester.startGesture(tester.getCenter(joystick));
      await gesture.moveBy(delta);
      await tester.pump(duration);
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 50));
    }

    Future<void> holdObject(String id) async {
      final object = find.byKey(Key('day4-object-$id'));
      final hold = await tester.startGesture(tester.getCenter(object));
      await tester.pump(const Duration(milliseconds: 2100));
      await hold.up();
      await tester.pump(const Duration(milliseconds: 50));
    }

    await moveWithStick(
      const Offset(70, 0),
      const Duration(milliseconds: 1100),
    );
    await moveWithStick(const Offset(0, 70), const Duration(seconds: 2));
    await moveWithStick(
      const Offset(-70, 0),
      const Duration(milliseconds: 4200),
    );
    await moveWithStick(
      const Offset(70, 0),
      const Duration(milliseconds: 3600),
    );
    await moveWithStick(
      const Offset(0, -70),
      const Duration(milliseconds: 1800),
    );
    await moveWithStick(
      const Offset(70, 0),
      const Duration(milliseconds: 1500),
    );
    await moveWithStick(
      const Offset(0, -70),
      const Duration(milliseconds: 3000),
    );
    await holdObject('fire-barrier');
    await moveWithStick(const Offset(70, 0), const Duration(milliseconds: 900));
    await moveWithStick(
      const Offset(0, -70),
      const Duration(milliseconds: 2000),
    );
    await moveWithStick(const Offset(0, 70), const Duration(milliseconds: 400));
    await holdObject('fire-seal');

    await tester.longPress(find.byKey(const Key('day4-secret-skip-trigger')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('day4-secret-skip-button')));
    await tester.pump();
    expect(find.textContaining('เตรียมบ้านกันไฟสำเร็จ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('day three summary enters day four', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Day3Screen()));
    await tester.pump();

    await tester.longPress(find.byKey(const Key('day3-secret-skip-trigger')));
    await tester.pump();
    final acknowledge = find.byKey(const Key('day3-acknowledge-button'));
    await tester.ensureVisible(acknowledge);
    await tester.tap(acknowledge);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byKey(const Key('day3-secret-skip-button')));
    await tester.pump();
    expect(find.text('จบวันที่ 3'), findsOneWidget);

    await tester.tap(find.byKey(const Key('day3-enter-day-four-button')));
    await tester.pumpAndSettle();
    expect(find.byType(Day4Screen), findsOneWidget);
    expect(find.text('ประกาศเตือนภัยวันที่ 4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('day four summary enters day five', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Day4Screen()));
    await tester.pump();

    await tester.longPress(find.byKey(const Key('day4-secret-skip-trigger')));
    await tester.pump();
    final acknowledge = find.byKey(const Key('day4-acknowledge-button'));
    await tester.ensureVisible(acknowledge);
    await tester.tap(acknowledge);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byKey(const Key('day4-secret-skip-button')));
    await tester.pump();
    expect(find.text('จบวันที่ 4'), findsOneWidget);

    await tester.tap(find.byKey(const Key('day4-enter-day-five-button')));
    await tester.pumpAndSettle();
    expect(find.byType(Day5Screen), findsOneWidget);
    expect(find.text('ประกาศเตือนภัยวันที่ 5'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('day five combines earthquake shelter and lightning warnings', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Day5Screen(initialWood: 3)),
    );
    await tester.pump();

    expect(find.text('ประกาศเตือนภัยวันที่ 5'), findsOneWidget);
    expect(find.textContaining('ซ่อมผนังที่ไหม้ตรงไหน'), findsOneWidget);
    expect(find.textContaining('มุดใต้โต๊ะ'), findsOneWidget);
    final acknowledge = find.byKey(const Key('day5-acknowledge-button'));
    await tester.ensureVisible(acknowledge);
    await tester.tap(acknowledge);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('DAY 5/7 · กลางวัน'), findsOneWidget);

    await tester.pump(const Duration(seconds: 39));
    expect(find.text('DAY 5/7 · กลางวัน'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('DAY 5/7 · กลางคืน'), findsOneWidget);
    expect(find.byKey(const Key('day2-lightning-zone-0')), findsOneWidget);
    expect(find.byKey(const Key('day5-object-table')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('day five summary enters day six', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Day5Screen()));
    await tester.pump();

    await tester.longPress(find.byKey(const Key('day5-secret-skip-trigger')));
    await tester.pump();
    final acknowledge = find.byKey(const Key('day5-acknowledge-button'));
    await tester.ensureVisible(acknowledge);
    await tester.tap(acknowledge);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byKey(const Key('day5-secret-skip-button')));
    await tester.pump();
    expect(find.text('จบวันที่ 5'), findsOneWidget);

    await tester.tap(find.byKey(const Key('day5-enter-day-six-button')));
    await tester.pumpAndSettle();
    expect(find.byType(Day6Screen), findsOneWidget);
    expect(find.text('ประกาศเตือนภัยวันที่ 6'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'day six repairs wall, finds radio clue, and combines flood fire',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: Day6Screen()));
      await tester.pump();

      expect(find.text('ประกาศเตือนภัยวันที่ 6'), findsOneWidget);
      expect(
        find.text('หิน 3 ก้อนจากก้อนหินนอกบ้าน เพื่อซ่อมกำแพงหิน'),
        findsOneWidget,
      );
      expect(find.textContaining('เบาะแสศูนย์วิจัย'), findsOneWidget);
      final acknowledge = find.byKey(const Key('day6-acknowledge-button'));
      await tester.ensureVisible(acknowledge);
      await tester.tap(acknowledge);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('DAY 6/7 · กลางวัน'), findsOneWidget);

      await tester.pump(const Duration(seconds: 34));
      expect(find.text('DAY 6/7 · กลางวัน'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1100));
      expect(find.text('DAY 6/7 · กลางคืน'), findsOneWidget);
      expect(find.byKey(const Key('day3-flood-water')), findsOneWidget);
      expect(find.textContaining('น้ำท่วม+ไฟ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('day six summary enters day seven', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Day6Screen()));
    await tester.pump();

    await tester.longPress(find.byKey(const Key('day6-secret-skip-trigger')));
    await tester.pump();
    final acknowledge = find.byKey(const Key('day6-acknowledge-button'));
    await tester.ensureVisible(acknowledge);
    await tester.tap(acknowledge);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byKey(const Key('day6-secret-skip-button')));
    await tester.pump();
    expect(find.text('จบวันที่ 6'), findsOneWidget);

    await tester.tap(find.byKey(const Key('day6-enter-day-seven-button')));
    await tester.pumpAndSettle();
    expect(find.byType(Day7Screen), findsOneWidget);
    expect(find.text('ประกาศเตือนภัยวันที่ 7'), findsOneWidget);
  });

  testWidgets('day seven opens north route and offers research switch', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: Day7Screen()));
    await tester.pump();

    expect(find.text('ประกาศเตือนภัยวันที่ 7'), findsOneWidget);
    expect(
      find.text(
        'ออกทางประตูด้านใต้แล้วไปทางทิศเหนือ เข้าศูนย์วิจัยและหาสวิตช์ปิดเครื่องสีแดง',
      ),
      findsOneWidget,
    );
    final acknowledge = find.byKey(const Key('day7-acknowledge-button'));
    await tester.ensureVisible(acknowledge);
    await tester.tap(acknowledge);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('DAY 7/7 · กลางวัน'), findsOneWidget);

    await tester.pump(const Duration(seconds: 39));
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('DAY 7/7 · กลางคืน'), findsOneWidget);
    expect(find.byKey(const Key('day7-research-switch')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('day one radio interaction remains available in the new room', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: Day1Screen()));
    await tester.pump();
    await tester.tap(find.byKey(const Key('day1-acknowledge-button')));
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.byKey(const Key('day1-object-radio')));
    await tester.pump();

    expect(find.text('วิทยุแจ้งเตือนแผ่นดินไหวในคืนนี้'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('day one joystick moves horizontally toward resources', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(const MaterialApp(home: Day1Screen()));
    await tester.pump();
    await tester.tap(find.byKey(const Key('day1-acknowledge-button')));
    await tester.pump(const Duration(milliseconds: 50));
    final spriteFinder = find.byType(PlayerSpriteSheet);
    expect(
      tester.widget<PlayerSpriteSheet>(spriteFinder).motion,
      PlayerMotionState.idle,
    );

    final rock = find.byKey(const Key('day1-object-rock-3'));
    final initialRockCenter = tester.getCenter(rock);
    final joystick = find.byKey(const Key('day1-virtual-joystick'));
    final gesture = await tester.startGesture(tester.getCenter(joystick));
    await gesture.moveBy(const Offset(35, 0));
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.getCenter(rock).dx, lessThan(initialRockCenter.dx));
    final runningSprite = tester.widget<PlayerSpriteSheet>(spriteFinder);
    expect(runningSprite.motion, PlayerMotionState.run);
    expect(runningSprite.direction, PlayerDirection8.right);

    await gesture.up();
    await tester.pump(const Duration(milliseconds: 50));
    final idleSprite = tester.widget<PlayerSpriteSheet>(spriteFinder);
    expect(idleSprite.motion, PlayerMotionState.idle);
    expect(idleSprite.direction, PlayerDirection8.right);
    expect(tester.takeException(), isNull);
  });

  testWidgets('nearby rocks show a pickaxe and animate while held', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(const MaterialApp(home: Day1Screen()));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('day1-acknowledge-button')));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();

    final rockSprite = find.byKey(const Key('day1-rock-sprite-rock-1'));
    expect(rockSprite, findsOneWidget);
    expect(tester.getSize(rockSprite), const Size(88, 78));
    expect(
      tester.getSize(find.byKey(const Key('day1-object-rock-1'))),
      const Size(112, 112),
    );
    for (final treeId in ['tree-1', 'tree-2', 'tree-3', 'tree-4']) {
      expect(find.byKey(Key('day1-tree-sprite-$treeId')), findsOneWidget);
    }
    expect(
      tester.getSize(find.byKey(const Key('day1-tree-sprite-tree-1'))).height,
      112,
    );
    expect(
      tester.getSize(find.byKey(const Key('day1-object-tree-1'))),
      const Size(136, 136),
    );

    final toolPrompt = find.byKey(const Key('day1-tool-prompt-rock'));
    expect(toolPrompt, findsNothing);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyS);
    await tester.pump(const Duration(seconds: 2));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
    await tester.pump(const Duration(seconds: 4));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyW);
    await tester.pump(const Duration(milliseconds: 2800));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyW);
    await tester.pump(const Duration(milliseconds: 50));
    expect(toolPrompt, findsOneWidget);
    expect(tester.getSize(toolPrompt), const Size(30, 30));
    final scene = tester.getRect(find.byKey(const Key('day1-topdown-scene')));
    final rock = find.byKey(const Key('day1-object-rock-3'));
    final rockCenter = tester.getCenter(rock);
    final promptCenter = tester.getCenter(toolPrompt);
    expect(promptCenter.dx, closeTo(rockCenter.dx, 1));
    expect(promptCenter.dy, lessThan(rockCenter.dy - 50));
    expect((promptCenter - scene.center).distance, greaterThan(8));

    final rockTarget = tester.getCenter(rock) + const Offset(-30, 0);
    final hold = await tester.startGesture(rockTarget);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('day1-interaction-progress')), findsOneWidget);
    expect(toolPrompt, findsNothing);
    final animation = find.byKey(const Key('day1-tool-animation-rock'));
    expect(animation, findsOneWidget);
    expect(tester.getSize(animation).height, closeTo(35 * 68 / 71, 0.1));

    Image toolFrame() => tester.widget<Image>(
      find.descendant(of: animation, matching: find.byType(Image)),
    );

    final firstFrame = toolFrame().key;
    await tester.pump(const Duration(milliseconds: 250));
    expect(toolFrame().key, isNot(firstFrame));

    await tester.pump(const Duration(milliseconds: 1750));
    await hold.up();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('เก็บหินได้ 1 ก้อน'), findsOneWidget);
    expect(animation, findsNothing);
    expect(toolPrompt, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('nearby trees show an axe and use the chopping sprite sheet', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(
      const MaterialApp(home: SurvivalDayScreen(currentDay: 1, initialWood: 2)),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('day1-acknowledge-button')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('ไม้ 0/3'), findsOneWidget);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyS);
    await tester.pump(const Duration(seconds: 2));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyS);
    expect(find.byKey(const Key('day1-camera-outside-house')), findsOneWidget);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
    await tester.pump(const Duration(milliseconds: 4800));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyS);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyS);
    await tester.pump(const Duration(milliseconds: 50));

    final toolPrompt = find.byKey(const Key('day1-tool-prompt-tree'));
    expect(toolPrompt, findsOneWidget);
    expect(tester.getSize(toolPrompt), const Size(30, 30));
    final tree = find.byKey(const Key('day1-object-tree-2'));
    expect(tester.getSize(tree), const Size(136, 136));
    final treeCenter = tester.getCenter(tree);
    final promptCenter = tester.getCenter(toolPrompt);
    expect(promptCenter.dx, closeTo(treeCenter.dx, 1));
    expect(promptCenter.dy, lessThan(treeCenter.dy - 50));
    final axeArt = find.byKey(const Key('day1-tool-icon-axe'));
    expect(tester.getCenter(axeArt), promptCenter);

    final hold = await tester.startGesture(tester.getCenter(tree));
    await tester.pump(const Duration(milliseconds: 100));
    expect(toolPrompt, findsNothing);
    final animation = find.byKey(const Key('day1-tool-animation-tree'));
    expect(animation, findsOneWidget);
    expect(
      tester
          .widget<Image>(
            find.descendant(of: animation, matching: find.byType(Image)),
          )
          .image,
      isA<AssetImage>().having(
        (image) => image.assetName,
        'assetName',
        'photo/axeSwing.png',
      ),
    );

    await tester.pump(const Duration(seconds: 2));
    await hold.up();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('เก็บไม้ได้ 1 ชิ้น'), findsOneWidget);
    expect(find.text('ไม้ 1/3'), findsOneWidget);
    expect(animation, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('day one keyboard controls animate and preserve facing', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: Day1Screen()));
    await tester.pump();
    await tester.tap(find.byKey(const Key('day1-acknowledge-button')));
    await tester.pump(const Duration(milliseconds: 50));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump(const Duration(milliseconds: 50));

    final sprite = tester.widget<PlayerSpriteSheet>(
      find.byType(PlayerSpriteSheet),
    );
    expect(sprite.motion, PlayerMotionState.run);
    expect(sprite.direction, PlayerDirection8.down);

    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump(const Duration(milliseconds: 50));
    final stoppedSprite = tester.widget<PlayerSpriteSheet>(
      find.byType(PlayerSpriteSheet),
    );
    expect(stoppedSprite.motion, PlayerMotionState.idle);
    expect(stoppedSprite.direction, PlayerDirection8.down);
    expect(tester.takeException(), isNull);
  });

  testWidgets('news anchor is centered and clear of the bottom strip', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: NewsIntroPage()));
    await tester.pump();

    final sceneRect = tester.getRect(find.byKey(const Key('newsroom-scene')));
    final anchorRect = tester.getRect(
      find.byKey(const Key('news-anchor-group')),
    );
    final emergencyRect = tester.getRect(
      find.byKey(const Key('news-emergency-card')),
    );
    final anchorImage = tester.widget<Image>(
      find.byKey(const Key('news-anchor-image')),
    );
    final eventImage = tester.widget<AnimatedGif>(
      find.byKey(const Key('news-event-image')),
    );

    expect(anchorRect.center.dy, closeTo(emergencyRect.center.dy, 1));
    expect(anchorRect.bottom, lessThanOrEqualTo(sceneRect.bottom - 9));
    expect(anchorImage.image, isA<AssetImage>());
    expect(
      (anchorImage.image as AssetImage).assetName,
      'assets/images/news_anchor.webp',
    );
    expect(eventImage.assetName, 'photo/natural-disasters-survival-roblox.gif');
  });

  testWidgets('newsroom scene fits a phone and keeps only the event image', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(const MaterialApp(home: NewsIntroPage()));
    await tester.pump();

    final scene = find.byKey(const Key('newsroom-scene'));
    final eventCard = find.byKey(const Key('news-emergency-card'));
    final eventImage = find.byKey(const Key('news-event-image'));
    final sceneRect = tester.getRect(scene);
    final cardRect = tester.getRect(eventCard);
    final imageRect = tester.getRect(eventImage);

    expect(sceneRect.left, greaterThanOrEqualTo(0));
    expect(sceneRect.right, lessThanOrEqualTo(390));
    expect(imageRect.left, closeTo(cardRect.left, 1));
    expect(imageRect.right, closeTo(cardRect.right, 1));
    expect(
      find.descendant(of: eventCard, matching: find.text('ถ่ายทอดสด')),
      findsNothing,
    );
    expect(
      find.descendant(of: eventCard, matching: find.text('ภาพเหตุการณ์')),
      findsNothing,
    );
    final layoutError = tester.takeException();
    expect(layoutError, isNull);
  });

  testWidgets(
    'legacy menu presents the minigame and puzzle in separate channels',
    (tester) async {
      await _openLegacyMenu(tester);

      _expectLegacyMenu(tester);
    },
  );

  testWidgets('fire decision demo scores correct choices', (tester) async {
    await _openLegacyMenu(tester);

    final fireDemoButton = find.byKey(const Key('fire-demo-button'));
    await tester.ensureVisible(fireDemoButton);
    await tester.pumpAndSettle();
    await tester.tap(fireDemoButton);
    await tester.pumpAndSettle();

    expect(find.text('สถานการณ์ 1 / 3'), findsOneWidget);
    await _answerAndContinue(tester, answerIndex: 0);
    expect(find.text('สถานการณ์ 2 / 3'), findsOneWidget);

    await _answerAndContinue(tester, answerIndex: 1);
    expect(find.text('สถานการณ์ 3 / 3'), findsOneWidget);

    await _answerAndContinue(tester, answerIndex: 2);
    expect(find.text('คุณตอบถูก 3 จาก 3 สถานการณ์'), findsOneWidget);
    expect(find.byKey(const Key('quiz-retry-button')), findsOneWidget);
  });

  testWidgets('fire level reaches the debris runner through the exit', (
    tester,
  ) async {
    await _openLegacyMenu(tester);

    final runnerButton = find.byKey(const Key('runner-card-button'));
    await tester.ensureVisible(runnerButton);
    await tester.pumpAndSettle();
    await tester.tap(runnerButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(
      find.text('เหตุการณ์จำลอง: ไฟไหม้ในอาคาร เดินตามลูกศรไปยังประตู'),
      findsOneWidget,
    );

    final joystick = find.byKey(const Key('room-virtual-joystick'));
    await tester.ensureVisible(joystick);
    await tester.pump();
    final gesture = await tester.startGesture(tester.getCenter(joystick));
    await gesture.moveBy(const Offset(0, -80));
    await tester.pump();

    for (var frame = 0; frame < 180; frame++) {
      if (find.text('ด่านไฟ · หนีออกจากอาคาร').evaluate().isNotEmpty) break;
      await tester.pump(const Duration(milliseconds: 16));
    }

    await gesture.up();
    await tester.pump();

    expect(find.text('ด่านไฟ · หนีออกจากอาคาร'), findsOneWidget);

    for (var step = 0; step < 11; step++) {
      await tester.tap(find.byIcon(Icons.arrow_forward));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.tap(find.text('ตรวจประตู'));
    await tester.pump();
    await tester.tap(find.text('ช่วย / เก็บ / เปิด'));
    await tester.pump(const Duration(seconds: 1));

    for (var frame = 0; frame < 180; frame++) {
      if (find.text('วิ่งฝ่าซากไปจุดปลอดภัย').evaluate().isNotEmpty) break;
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(find.text('วิ่งฝ่าซากไปจุดปลอดภัย'), findsOneWidget);
    expect(find.byKey(const Key('runner-jump-button')), findsOneWidget);

    final gameWidget = tester.widget<GameWidget<EarthquakeEscapeGame>>(
      find.byType(GameWidget<EarthquakeEscapeGame>),
    );
    final game = gameWidget.game!;
    final jumpedObstacles = <DebrisObstacle>{};
    final obstacleHeights = <double>{};
    var sawEscapeDoor = false;

    for (var frame = 0; frame < 1400; frame++) {
      for (final obstacle in game.children.whereType<DebrisObstacle>()) {
        obstacleHeights.add(obstacle.height);
        if (!jumpedObstacles.contains(obstacle) &&
            obstacle.x <= 170 &&
            obstacle.x > 80) {
          if (game.jump()) {
            jumpedObstacles.add(obstacle);
          }
        }
      }

      if (find.text('YOU ESCAPED DAY 1').evaluate().isNotEmpty) break;
      await tester.pump(const Duration(milliseconds: 16));
      sawEscapeDoor |= game.children.whereType<EscapeDoor>().isNotEmpty;
      if (game.isFinished) break;
    }

    expect(obstacleHeights, containsAll([48.0, 64.0, 80.0]));
    expect(
      game.score,
      6,
      reason: 'finished=${game.isFinished}, jumped=${jumpedObstacles.length}',
    );
    expect(game.isFinished, isTrue);
    expect(
      sawEscapeDoor,
      isTrue,
      reason: 'score=${game.score}, jumped=${jumpedObstacles.length}',
    );
    expect(find.text('YOU ESCAPED DAY 1'), findsOneWidget);
    expect(find.byKey(const Key('level-2-start-button')), findsNothing);

    await tester.tap(find.byKey(const Key('level-complete-home-button')));
    await tester.pumpAndSettle();
    expect(find.text('เริ่มด่าน 2'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(find.byKey(const Key('flood-level-button')))
          .onPressed,
      isNotNull,
    );
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('flood_level_unlocked'), isTrue);

    await tester.pumpWidget(const EscapeApp(key: ValueKey('restarted-app')));
    await tester.pumpAndSettle();
    await _openLegacyMenu(tester);
    expect(find.text('เริ่มด่าน 2'), findsOneWidget);

    final floodButton = find.byKey(const Key('flood-level-button'));
    await tester.ensureVisible(floodButton);
    await tester.pumpAndSettle();
    expect(floodButton.hitTestable(), findsOneWidget);
    await tester.tap(floodButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(FloodEscapeScreen), findsOneWidget);
    expect(find.text('ด่าน 2: น้ำท่วม'), findsOneWidget);
    expect(find.text('ระดับน้ำ'), findsOneWidget);
    expect(find.text('เกาะกำแพง'), findsOneWidget);

    for (var step = 0; step < 5; step++) {
      await tester.tap(find.byTooltip('เดินขวา'));
      await tester.pump();
    }
    await tester.tap(find.text('ปีนขึ้น'));
    await tester.pump();
    await tester.tap(find.text('ปีนลง'));
    await tester.pump();
    expect(find.text('ลงถึงพื้นแล้ว ระวังระดับน้ำ'), findsOneWidget);

    for (var step = 0; step < 3; step++) {
      await tester.tap(find.text('ปีนขึ้น'));
      await tester.pump();
    }
    expect(find.text('ฉากสะพานสูง'), findsOneWidget);
    expect(find.text('กระโดด'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('bridge-left')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(find.byKey(const ValueKey('bridge-right')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.tap(find.byKey(const ValueKey('bridge-left')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));

    expect(
      find.text('ปีนถึงยอดตึกใน 10 วินาที รับรางวัล 500 ฿'),
      findsOneWidget,
    );
  });
}

Future<void> _openLegacyMenu(WidgetTester tester) async {
  await tester.pumpWidget(const EscapeApp());
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('legacy-menu-expansion')));
  await tester.pumpAndSettle();
  final oldMenuButton = find.byKey(const Key('open-legacy-menu-button'));
  await tester.ensureVisible(oldMenuButton);
  await tester.tap(oldMenuButton);
  await tester.pumpAndSettle();
}

void _expectLegacyMenu(WidgetTester tester) {
  expect(find.text('LEVEL 01 · FIRE ESCAPE'), findsOneWidget);
  expect(find.text('LEVEL 02 · FLOOD ESCAPE'), findsOneWidget);
  expect(find.text('CHANNEL 02 · PUZZLE'), findsOneWidget);
  expect(find.text('ด่านหนีไฟ'), findsOneWidget);
  expect(find.text('ด่านน้ำท่วม'), findsOneWidget);
  expect(find.text('พัซเซิลตอบคำถาม'), findsOneWidget);
  expect(find.byKey(const Key('runner-card-button')), findsOneWidget);
  expect(find.text('ล็อก · ผ่านด่าน 1 ก่อน'), findsOneWidget);
  expect(
    tester
        .widget<OutlinedButton>(find.byKey(const Key('flood-level-button')))
        .onPressed,
    isNull,
  );
  expect(find.byKey(const Key('fire-demo-button')), findsOneWidget);
}

Future<void> _answerAndContinue(
  WidgetTester tester, {
  required int answerIndex,
}) async {
  final answer = find.byKey(Key('answer-$answerIndex'));
  await tester.ensureVisible(answer);
  await tester.tap(answer);
  await tester.pumpAndSettle();

  final nextButton = find.byKey(const Key('scenario-next-button'));
  await tester.ensureVisible(nextButton);
  await tester.tap(nextButton);
  await tester.pumpAndSettle();
}
