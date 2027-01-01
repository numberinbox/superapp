import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:superapp/main.dart';

void main() {
  late List<String> done;

  Future<void> open(WidgetTester tester, AppLifecycleState state) async {
    done = [];
    tester.binding.handleAppLifecycleStateChanged(state);
    openApps(
      startMail: () async {
        done.add('mail');
        return const SizedBox();
      },
      startChat: () async {
        done.add('chat');
        return const SizedBox();
      },
      show: (mail, chat) => done.add('shown'),
      waitForScreen: true,
    );
    await tester.pump();
  }

  testWidgets('a notification starts both apps and draws nothing', (
    tester,
  ) async {
    await open(tester, AppLifecycleState.detached);
    expect(done, ['mail', 'chat']);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(done, ['mail', 'chat', 'shown']);
  });

  for (final fails in [false, true]) {
    test('chat starts once mail has ${fails ? 'failed' : 'started'}', () async {
      final mail = Completer<Widget>();
      var chatStarts = 0;
      openApps(
        startMail: () => mail.future,
        startChat: () async {
          chatStarts++;
          return const SizedBox();
        },
        show: (_, _) {},
        waitForScreen: false,
      );
      await pumpEventQueue();
      expect(chatStarts, 0);

      fails ? mail.completeError('broke') : mail.complete(const SizedBox());
      await pumpEventQueue();
      expect(chatStarts, 1);
    });
  }

  for (final broken in ['mail', 'chat']) {
    test('$broken failing to start is reported once', () async {
      final reported = <Object>[];
      var opened = 0;
      Future<Widget> start(String app) async {
        if (app == broken) throw '$app broke';
        opened++;
        return const SizedBox();
      }

      openApps(
        startMail: () => start('mail'),
        startChat: () => start('chat'),
        show: (_, _) {},
        waitForScreen: false,
        report: (error, _) => reported.add(error),
      );
      await pumpEventQueue();

      expect(reported, ['$broken broke']);
      expect(opened, 1);
    });
  }

  testWidgets('a person opening the app sees it at once', (tester) async {
    await open(tester, AppLifecycleState.resumed);

    expect(done, containsAll(['mail', 'chat', 'shown']));
  });
}
