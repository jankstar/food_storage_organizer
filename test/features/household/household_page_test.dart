import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/app/household_controller.dart';
import 'package:food_storage_organizer/data/repositories/household.dart';
import 'package:food_storage_organizer/data/repositories/product.dart';
import 'package:food_storage_organizer/features/household/qr_view.dart';
import 'package:food_storage_organizer/features/scanner/scan_camera.dart';
import 'package:food_storage_organizer/network/discovery/peer.dart';
import 'package:food_storage_organizer/network/pairing/invitation.dart';
import 'package:food_storage_organizer/network/pairing/pairing_inviter.dart';
import 'package:food_storage_organizer/network/pairing/pairing_joiner.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

import '../../support/fakes.dart';
import '../../support/lan.dart';
import '../../support/languages.dart';

const _noHousehold = 'Dieses Gerät gehört noch zu keinem Haushalt.';

void main() {
  String? clipboard;

  void prepare(
    WidgetTester tester, {
    String language = 'de',
    Size size = const Size(800, 1400),
  }) {
    useLanguages(tester, [language]);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    clipboard = null;
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        switch (call.method) {
          case 'Clipboard.setData':
            clipboard = (call.arguments as Map)['text'] as String;
          case 'Clipboard.getData':
            return {'text': clipboard};
          case 'Clipboard.hasStrings':
            return {'value': clipboard != null};
        }
        return null;
      });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
  }

  /// Lets real files and simulated time go on.
  Future<void> pumpUntil(WidgetTester tester, bool Function() condition) async {
    for (var i = 0; i < 1000 && !condition(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
      await tester.pump(const Duration(milliseconds: 2));
    }
    expect(condition(), isTrue);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> see(WidgetTester tester, Finder finder) =>
      pumpUntil(tester, () => finder.evaluate().isNotEmpty);
  Future<void> seeText(WidgetTester tester, String text) =>
      see(tester, find.textContaining(text));

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text(text).last);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// Presses the main button, whose text may also be the title.
  Future<void> press(WidgetTester tester, String text) async {
    final button = find.widgetWithText(FilledButton, text);
    await tester.ensureVisible(button);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(button);
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> open(WidgetTester tester, LanDevice device) async {
    await tester.pumpWidget(device.app);
    await tester.pump(const Duration(milliseconds: 500));
    await tapText(
      tester,
      find.text('Haushalt').evaluate().isEmpty ? 'Household' : 'Haushalt',
    );
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 200));
  }

  /// Runs [action] with real time.
  Future<T> real<T>(WidgetTester tester, Future<T> Function() action) async {
    late T result;
    await tester.runAsync(() async => result = await action());
    return result;
  }

  Finder field(String label) => find.widgetWithText(TextField, label);

  testWidgets('without a household: create one', (tester) async {
    prepare(tester);
    final lan = Lan();
    final device = await real(tester, lan.add);
    await open(tester, device);
    await seeText(tester, _noHousehold);
    expect(find.text('Haushalt beitreten'), findsOneWidget);
    // What was there before is still there.
    for (final text in ['Diagnose', 'App-Version', 'English']) {
      expect(find.text(text), findsOneWidget);
    }

    await tapText(tester, 'Haushalt anlegen');
    expect(
      tester.widget<TextField>(field('Gerätename')).controller!.text,
      'iPhone',
    );
    await press(tester, 'Haushalt anlegen');
    expect(find.text('Bitte einen Namen eingeben.'), findsOneWidget);
    await tester.enterText(field('Dein Name'), '  Anna ');
    await press(tester, 'Haushalt anlegen');
    await seeText(tester, 'Gerät aufnehmen');

    expect(find.text('Anna'), findsOneWidget);
    expect(find.text('iPhone'), findsOneWidget);
    expect(find.text('Dieses Gerät'), findsOneWidget);
    expect(find.textContaining(_noHousehold), findsNothing);
    expect(find.text('Diagnose'), findsOneWidget);
    expect(lan.announcing, [device]);
    await close(tester);
  });

  testWidgets('the default name of a Mac', (tester) async {
    prepare(tester);
    final device = await real(
      tester,
      () => Lan().add(platform: PeerPlatform.macos),
    );
    await open(tester, device);
    await seeText(tester, _noHousehold);
    await tapText(tester, 'Haushalt beitreten');
    expect(
      tester.widget<TextField>(field('Gerätename')).controller!.text,
      'Mac',
    );
    await close(tester);
  });

  group('admitting', () {
    late LanDevice host;
    late LanDevice guest;

    Future<void> openInvitation(WidgetTester tester) async {
      prepare(tester);
      final lan = Lan();
      host = await real(tester, lan.add);
      guest = await real(tester, () => lan.add(platform: PeerPlatform.macos));
      await real(tester, () => host.create('Anna', 'iPhone'));
      await open(tester, host);
      await seeText(tester, 'Gerät aufnehmen');
      await tapText(tester, 'Gerät aufnehmen');
      await see(tester, find.byType(QrView));
    }

    Future<void> ask(WidgetTester tester) async {
      await real(
        tester,
        () => guest.join(
          Invitation.tryParse(host.inviter.invitation!.encode())!,
          name: 'Mac im Büro',
        ),
      );
      await seeText(tester, '„Mac im Büro“ möchte beitreten.');
    }

    testWidgets('own device', (tester) async {
      await openInvitation(tester);
      await ask(tester);
      expect(find.text('Mac'), findsOneWidget);
      expect(find.byType(QrView), findsNothing);
      // Without a choice, nothing is confirmed.
      final button = find.widgetWithText(FilledButton, 'Aufnehmen');
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      await tapText(tester, 'Mein Gerät');
      await tester.tap(button);
      await seeText(tester, '„Mac im Büro“ gehört jetzt zum Haushalt.');
      await see(tester, find.text('Mac im Büro'));
      expect(find.text('Anna'), findsOneWidget);
      expect(await real(tester, guest.joined), isNull);
      await close(tester);
    });

    testWidgets('new member', (tester) async {
      await openInvitation(tester);
      await ask(tester);
      await tapText(tester, 'Neues Mitglied');
      final button = find.widgetWithText(FilledButton, 'Aufnehmen');
      await tester.tap(button);
      await tester.pump();
      expect(find.text('Bitte einen Namen eingeben.'), findsOneWidget);
      expect(host.inviter.request, isNotNull);
      await tester.enterText(field('Name des Mitglieds'), 'Ben');
      await tester.tap(button);
      await see(tester, find.text('Ben'));
      expect(await real(tester, guest.joined), isNull);

      // Then Ben can be chosen for the next one, too.
      await tapText(tester, 'Gerät aufnehmen');
      await see(tester, find.byType(QrView));
      final third = await real(tester, () => Lan().add());
      expect(third.household.discovery, isNull);
      await close(tester);
    });

    testWidgets('declined', (tester) async {
      await openInvitation(tester);
      await ask(tester);
      await tapText(tester, 'Ablehnen');
      await seeText(tester, 'Die Einladung ist nicht mehr gültig.');
      final result = await real(tester, guest.joined);
      expect((result! as JoinFailed).failure, JoinFailure.declined);
      await tapText(tester, 'Neue Einladung');
      await see(tester, find.byType(QrView));
      await close(tester);
    });

    testWidgets('leaving the page ends the invitation (S-02)', (tester) async {
      await openInvitation(tester);
      expect(host.inviter.invitation, isNotNull);
      await tester.tap(find.byTooltip('Zurück'));
      await pumpUntil(tester, () => host.inviter.invitation == null);

      // Another area counts, too.
      await tapText(tester, 'Gerät aufnehmen');
      await see(tester, find.byType(QrView));
      await tapText(tester, 'Einkauf');
      await pumpUntil(tester, () => host.inviter.invitation == null);
      await tapText(tester, 'Haushalt');
      expect(find.text('Neue Einladung'), findsOneWidget);
      await close(tester);
    });
  });

  group('the invitation', () {
    late Harness h;

    Future<void> openInvitation(WidgetTester tester) async {
      prepare(tester);
      h = Harness();
      await tester.runAsync(
        () => h.database.customStatement(
          "INSERT INTO household VALUES ('household', '$ownId', '', '[]')",
        ),
      );
      await tester.pumpWidget(h.app);
      await tester.pumpAndSettle();
      await tapText(tester, 'Haushalt');
      await seeText(tester, 'Gerät aufnehmen');
      await tapText(tester, 'Gerät aufnehmen');
    }

    Future<void> stop(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      h.householdController.dispose();
      await tester.pump(const Duration(milliseconds: 200));
    }

    testWidgets('shows the time left and can be renewed (B-52)', (
      tester,
    ) async {
      await openInvitation(tester);
      expect(find.text('Noch 5:00 gültig'), findsOneWidget);
      h.now = h.now.add(const Duration(minutes: 3, milliseconds: 55500));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Noch 1:05 gültig'), findsOneWidget);
      final first = h.householdController.inviter!.invitation!;
      h.now = h.now.add(const Duration(minutes: 2));
      await tester.pump(const Duration(minutes: 5));
      await tester.pump();
      expect(find.text('Die Einladung ist nicht mehr gültig.'), findsOneWidget);
      expect(find.byType(QrView), findsNothing);
      await tapText(tester, 'Neue Einladung');
      expect(find.text('Noch 5:00 gültig'), findsOneWidget);
      expect(
        h.householdController.inviter!.invitation!.secret,
        isNot(first.secret),
      );
      await stop(tester);
    });

    testWidgets('stays valid in the background until it expires (S-02)', (
      tester,
    ) async {
      await openInvitation(tester);
      final states = [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ];
      for (final state in states) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      h.now = h.now.add(const Duration(minutes: 4));
      await tester.pump(const Duration(minutes: 4));
      for (final state in [
        ...states.reversed.skip(1),
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Noch 1:00 gültig'), findsOneWidget);
      await stop(tester);
    });

    testWidgets('is copied as text', (tester) async {
      await openInvitation(tester);
      await tapText(tester, 'Einladung kopieren');
      expect(find.text('Einladung kopiert'), findsOneWidget);
      expect(clipboard, h.householdController.inviter!.invitation!.encode());
      await stop(tester);
    });

    testWidgets('the QR code is dark on white in dark mode, too', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await openInvitation(tester);
      final view = find.byType(QrView);
      expect(Theme.of(tester.element(view)).brightness, Brightness.dark);
      expect(find.bySemanticsLabel('QR-Code der Einladung'), findsOneWidget);

      final data = tester.widget<QrView>(view).data;
      expect(data, h.householdController.inviter!.invitation!.encode());
      final code = QrImage(QrCode(payload: QrPayload.fromString(data)));
      final modules = code.moduleCount + 2 * QrPainter.border;
      const scale = 4;
      final recorder = ui.PictureRecorder();
      final paint = tester.widget<CustomPaint>(
        find.descendant(of: view, matching: find.byType(CustomPaint)),
      );
      final size = modules * scale;
      paint.painter!.paint(Canvas(recorder), Size.square(size.toDouble()));
      final bytes = await real(tester, () async {
        final image = await recorder.endRecording().toImage(size, size);
        return (await image.toByteData(
          format: ui.ImageByteFormat.rawStraightRgba,
        ))!;
      });
      for (var row = 0; row < modules; row++) {
        for (var column = 0; column < modules; column++) {
          final x = column * scale + scale ~/ 2;
          final y = row * scale + scale ~/ 2;
          final r = row - QrPainter.border;
          final c = column - QrPainter.border;
          final isInside =
              r >= 0 && c >= 0 && r < code.moduleCount && c < code.moduleCount;
          expect(
            bytes.getUint32((y * size + x) * 4),
            isInside && code.isDark(r, c) ? 0x000000ff : 0xffffffff,
            reason: '$row, $column',
          );
        }
      }
      await stop(tester);
    });
  });

  group('joining', () {
    late Lan lan;
    late LanDevice host;
    late LanDevice guest;

    Future<void> openJoin(WidgetTester tester, {bool withData = false}) async {
      prepare(tester);
      lan = Lan();
      host = await real(tester, lan.add);
      guest = await real(tester, () => lan.add(platform: PeerPlatform.macos));
      await real(tester, () => host.create('Anna', 'iPhone'));
      if (withData) {
        await real(tester, () async {
          for (final name in ['Reis', 'Mehl']) {
            await guest.app.products.create(ProductDraft(name: name));
          }
          await guest.app.shopping.addText('Milch');
        });
      }
      await open(tester, guest);
      await seeText(tester, _noHousehold);
      await tapText(tester, 'Haushalt beitreten');
    }

    Future<String> invite(WidgetTester tester) async =>
        (await real(tester, host.invite)).encode();

    Future<void> paste(WidgetTester tester, String text) async {
      clipboard = '\n$text ';
      await tester.tap(find.byTooltip('Einladung einfügen'));
      await tester.pump();
      await tester.pump();
      await tapText(tester, 'Beitreten');
    }

    Future<void> accept(WidgetTester tester) =>
        real(tester, () => host.inviter.accept(const NewMember('Ben')));

    testWidgets('with pasted text', (tester) async {
      await openJoin(tester);
      await paste(tester, await invite(tester));
      // Without own data there is nothing to ask.
      expect(find.byType(AlertDialog), findsNothing);
      await seeText(tester, 'Bitte auf dem anderen Gerät bestätigen');
      await pumpUntil(tester, () => host.inviter.request != null);
      expect(host.inviter.request!.name, 'Mac');
      await accept(tester);
      await see(tester, find.text('Ben'));
      expect(find.text('Dieses Gerät gehört jetzt zum Haushalt.'), findsOne);
      expect(find.text('Anna'), findsOneWidget);
      expect(find.text('Dieses Gerät'), findsOneWidget);
      expect(find.text('Gerät aufnehmen'), findsOneWidget);
      await close(tester);
    });

    testWidgets('with the camera, which reads only QR codes here', (
      tester,
    ) async {
      await openJoin(tester);
      final text = await invite(tester);
      await tapText(tester, 'QR-Code lesen');
      final camera = guest.cameras.all.single;
      expect(camera.target, ScanTarget.invitation);
      expect(find.byType(TextField).hitTestable(), findsNothing);
      expect(
        find.text('Halte den QR-Code der Einladung vor die Kamera.'),
        findsOneWidget,
      );
      camera.show('https://example.org');
      await tester.pump();
      await tester.pump();
      expect(
        find.text('Dieser QR-Code ist keine gültige Einladung.'),
        findsOneWidget,
      );
      camera
        ..show(text)
        ..show(text);
      await seeText(tester, 'Bitte auf dem anderen Gerät bestätigen');
      expect(guest.cameras.on, 0);
      await close(tester);
    });

    testWidgets('asks what to do with own data (S-08)', (tester) async {
      await openJoin(tester, withData: true);
      final text = await invite(tester);
      await paste(tester, text);
      await see(tester, find.byType(AlertDialog));
      expect(
        find.textContaining('2 Produkte und 1 Eintrag auf der Einkaufsliste'),
        findsOneWidget,
      );
      await tapText(tester, 'Abbrechen');
      expect(host.inviter.request, isNull);
      expect(find.text('Beitreten'), findsOneWidget);

      await tapText(tester, 'Beitreten');
      await see(tester, find.byType(AlertDialog));
      await tapText(tester, 'Leer beginnen');
      await pumpUntil(tester, () => host.inviter.request != null);
      Future<OwnData> data() =>
          real(tester, guest.household.repository.ownData);
      expect(await data(), (products: 2, entries: 1));
      await accept(tester);
      await see(tester, find.text('Ben'));
      expect(await data(), (products: 0, entries: 0));
      await close(tester);
    });

    testWidgets('keeps own data', (tester) async {
      await openJoin(tester, withData: true);
      await paste(tester, await invite(tester));
      await see(tester, find.byType(AlertDialog));
      await tapText(tester, 'Übernehmen');
      await pumpUntil(tester, () => host.inviter.request != null);
      await accept(tester);
      await see(tester, find.text('Ben'));
      expect(await real(tester, guest.household.repository.ownData), (
        products: 2,
        entries: 1,
      ));
      await close(tester);
    });

    testWidgets('tells failures apart (B-57)', (tester) async {
      await openJoin(tester);
      await paste(tester, 'https://example.org');
      expect(find.text('Das ist keine gültige Einladung.'), findsOneWidget);

      final text = await invite(tester);
      await paste(tester, text);
      await pumpUntil(tester, () => host.inviter.request != null);
      await real(tester, host.inviter.decline);
      await seeText(tester, 'auf dem anderen Gerät abgelehnt');

      await tapText(tester, 'Beitreten');
      await seeText(tester, 'Die Einladung wurde schon verwendet.');

      final ended = await invite(tester);
      await real(tester, host.inviter.end);
      await paste(tester, ended);
      await seeText(tester, 'Die Einladung ist abgelaufen.');

      final last = await invite(tester);
      await real(tester, host.stop);
      await paste(tester, last);
      await seeText(tester, 'Das andere Gerät wird gesucht');
      await tester.pump(const Duration(seconds: 61));
      await seeText(tester, 'Das andere Gerät wurde nicht gefunden.');

      // Another input removes the message.
      await tester.enterText(field('Einladung'), 'x');
      await tester.pump();
      expect(find.textContaining('nicht gefunden'), findsNothing);
      await close(tester);
    });

    testWidgets('can be cancelled, and ends with the page', (tester) async {
      await openJoin(tester);
      final text = await invite(tester);
      await paste(tester, text);
      await seeText(tester, 'Bitte auf dem anderen Gerät bestätigen');
      await tapText(tester, 'Abbrechen');
      await see(tester, find.text('Beitreten'));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tapText(tester, 'Beitreten');
      await seeText(tester, 'Bitte auf dem anderen Gerät bestätigen');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await pumpUntil(tester, () => !lan.searching.contains(guest));
      await seeText(tester, _noHousehold);
      expect(guest.household.joinState, isNull);
      await close(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  });

  testWidgets('an unreadable key is reported, the app stays usable', (
    tester,
  ) async {
    prepare(tester);
    final device = await real(tester, Lan().add);
    await real(tester, () async {
      await device.create('Anna');
      await device.stop();
      device.keys.canRead = false;
      await device.start();
    });
    await open(tester, device);
    await seeText(tester, 'Der Schlüssel dieses Geräts lässt sich nicht');
    expect(find.text('Anna'), findsOneWidget);
    final admit = find.widgetWithText(ListTile, 'Gerät aufnehmen');
    expect(tester.widget<ListTile>(admit).enabled, isFalse);
    await tapText(tester, 'Diagnose');
    expect(find.text(device.id), findsOneWidget);
    await tester.tap(find.byTooltip('Zurück'));
    await tester.pump(const Duration(seconds: 1));

    device.keys.canRead = true;
    await tapText(tester, 'Erneut versuchen');
    await pumpUntil(tester, () => device.household.hasKey);
    expect(find.textContaining('lässt sich nicht lesen'), findsNothing);
    expect(tester.widget<ListTile>(admit).enabled, isTrue);
    await close(tester);
  });

  testWidgets('a device with data of another one asks for admission', (
    tester,
  ) async {
    prepare(tester);
    final device = await real(tester, Lan().add);
    await real(tester, () async {
      await device.create('Anna');
      await device.stop();
      device.keys.keys.clear();
      await device.start();
    });
    await open(tester, device);
    await seeText(tester, 'erneut in den Haushalt aufgenommen werden');
    expect(find.text('Haushalt beitreten'), findsOneWidget);
    expect(find.text('Anna'), findsNothing);
    await close(tester);
  });

  testWidgets('an unknown device has neither name nor member (S-06)', (
    tester,
  ) async {
    prepare(tester);
    final lan = Lan();
    final devices = await real(tester, () async {
      final [first, second, third] = [
        for (var i = 0; i < 3; i++) await lan.add(),
      ];
      await first.create('Anna');
      await pair(first, second);
      await pair(second, third, owner: const NewMember('Ben'));
      for (var i = 0; (await first.overview).unassigned.isEmpty; i++) {
        if (i > 1000) fail('not added');
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      return [first, second, third];
    });
    await open(tester, devices.first);
    await seeText(tester, 'Unbekanntes Gerät');
    expect(find.text('Noch keinem Mitglied zugeordnet'), findsOneWidget);
    expect(find.text('Ben'), findsNothing);
    await close(tester);
  });

  for (final language in ['de', 'en']) {
    testWidgets('all pages fit with large text on a small screen ($language)', (
      tester,
    ) async {
      prepare(tester, language: language, size: const Size(320, 568));
      tester.platformDispatcher.textScaleFactorTestValue = 2.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      final isGerman = language == 'de';
      String text(String german, String english) => isGerman ? german : english;

      /// Without a gesture, which would select text in a field.
      Future<void> reach(String label, {bool isButton = false}) async {
        final target = isButton
            ? find.widgetWithText(FilledButton, label)
            : find.text(label);
        final position = tester
            .state<ScrollableState>(
              find
                  .byWidgetPredicate(
                    (w) => w is Scrollable && w.axis == Axis.vertical,
                  )
                  .hitTestable()
                  .first,
            )
            .position;
        // From the top to the end, until the content is loaded.
        position.jumpTo(0);
        await pumpUntil(tester, () {
          if (target.evaluate().isNotEmpty) {
            // At once, before the content moves again.
            unawaited(Scrollable.ensureVisible(target.evaluate().first));
            return true;
          }
          final next = position.pixels + 50;
          position.jumpTo(next > position.maxScrollExtent ? 0 : next);
          return false;
        });
        await tester.ensureVisible(target.first);
        await tester.pump(const Duration(milliseconds: 100));
      }

      final lan = Lan();
      final host = await real(tester, lan.add);
      final guest = await real(tester, lan.add);
      await real(
        tester,
        () => guest.app.products.create(const ProductDraft(name: 'Reis')),
      );
      final createLabel = text('Haushalt anlegen', 'Create household');
      final joinLabel = text('Haushalt beitreten', 'Join household');
      final admitLabel = text('Gerät aufnehmen', 'Add device');

      await open(tester, host);
      await seeText(tester, text('Haushalt.', 'household'));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await reach(createLabel);
      await tapText(tester, createLabel);
      await reach(text('Dein Name', 'Your name'));
      await tester.enterText(field(text('Dein Name', 'Your name')), 'Anna');
      await reach(createLabel, isButton: true);
      await press(tester, createLabel);
      await pumpUntil(tester, () => host.household.discovery != null);
      await reach(admitLabel);
      await tapText(tester, admitLabel);
      await pumpUntil(tester, () => host.inviter.invitation != null);
      await reach(text('Einladung kopieren', 'Copy invitation'));
      final invitation = host.inviter.invitation!;
      await real(
        tester,
        () => guest.join(invitation, name: 'Ein ziemlich langer Gerätename'),
      );
      await pumpUntil(tester, () => host.inviter.request != null);
      await reach(text('Neues Mitglied', 'New member'));
      await tapText(tester, text('Neues Mitglied', 'New member'));
      await reach(text('Aufnehmen', 'Add'), isButton: true);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await close(tester);
      await real(tester, guest.household.cancelJoin);

      final next = await real(tester, host.invite);
      await open(tester, guest);
      await seeText(tester, text('Haushalt.', 'household'));
      await reach(joinLabel);
      await tapText(tester, joinLabel);
      await reach(text('Einladung', 'Invitation'));
      await tester.enterText(find.byType(TextField).last, next.encode());
      await tester.pump();
      await reach(text('Beitreten', 'Join'), isButton: true);
      await tapText(tester, text('Beitreten', 'Join'));
      await see(tester, find.byType(AlertDialog));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await tapText(tester, text('Übernehmen', 'Keep'));
      await seeText(
        tester,
        text('Bitte auf dem anderen', 'Please confirm on the other'),
      );
      expect(tester.takeException(), isNull);
      semantics.dispose();
      await close(tester);
    });
  }
}
