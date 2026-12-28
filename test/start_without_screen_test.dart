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

  testWidgets('a person opening the app sees it at once', (tester) async {
    await open(tester, AppLifecycleState.resumed);

    expect(done, containsAll(['mail', 'chat', 'shown']));
  });
}
