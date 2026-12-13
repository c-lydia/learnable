import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:learnable/identity/app_session.dart';
import 'package:learnable/identity/learning_api.dart';
import 'package:learnable/learning_journey.dart';
import 'package:learnable/main.dart';
import 'package:learnable/world_map_painter.dart';

class FakeLearningApi extends LearningApi {
  AccountSnapshot? account;
  int saveFailures = 0;
  int signInRequests = 0;
  bool logoutFails = false;
  Completer<AccountSnapshot?>? restorePending;
  @override
  bool supportsSignIn = true;

  @override
  Future<AccountSnapshot?> restore() async =>
      restorePending == null ? account : await restorePending!.future;
  @override
  Future<void> signIn() async {
    signInRequests++;
  }

  @override
  Future<void> saveIntro(String csrfToken) async {
    if (saveFailures-- > 0) throw const ApiFailure('Offline');
    account = AccountSnapshot(
      id: account!.id,
      name: account!.name,
      csrfToken: account!.csrfToken,
      introCompleted: true,
    );
  }

  @override
  Future<void> signOut(String csrfToken) async {
    if (logoutFails) throw const ApiFailure('Offline');
    account = null;
  }

  @override
  void close() {}
}

const alice = AccountSnapshot(
  id: 'alice',
  name: 'Alice',
  csrfToken: 'csrf-alice',
  introCompleted: false,
);

void main() {
  testWidgets('Welcome offers real sign-in and an explicit guest preview', (
    tester,
  ) async {
    final api = FakeLearningApi();
    await tester.pumpWidget(LearnableApp(api: api));
    await tester.pumpAndSettle();
    expect(find.text('Every journey begins with curiosity.'), findsOneWidget);
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(api.signInRequests, 1);
    expect(find.text('The Aether Archipelago'), findsNothing);
    await tester.tap(find.text('Explore without signing in'));
    await tester.pumpAndSettle();
    expect(find.text('The Aether Archipelago'), findsOneWidget);
  });

  testWidgets('Failed save is retried and a fresh app restores completion', (
    tester,
  ) async {
    final api = FakeLearningApi()
      ..account = alice
      ..saveFailures = 1;
    await tester.pumpWidget(LearnableApp(api: api));
    await tester.pumpAndSettle();
    await tester.tapAt(WorldMapPainter.workshopCenter(const Size(800, 600)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start lesson'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('The motor driver'));
    await tester.tap(find.text('The motor driver'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Complete lesson'));
    await tester.tap(find.text('Complete lesson'));
    await tester.pumpAndSettle();
    expect(find.text('Not saved yet'), findsOneWidget);
    expect(api.account!.introCompleted, isFalse);
    await tester.ensureVisible(find.text('Retry saving'));
    await tester.tap(find.text('Retry saving'));
    await tester.pumpAndSettle();
    expect(find.text('Saved to your account'), findsOneWidget);
    expect(api.account!.introCompleted, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(LearnableApp(api: api));
    await tester.pumpAndSettle();
    expect(find.text('Workshop ✓'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Account'));
    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    expect(find.text('Alice'), findsOneWidget);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Workshop ✓'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test(
    'Late session restore does not override a chosen guest preview',
    () async {
      final api = FakeLearningApi()
        ..restorePending = Completer<AccountSnapshot?>();
      final session = AppSession(api: api);
      final loading = session.initialize();
      session.explore();
      api.restorePending!.complete(alice);
      await loading;
      expect(session.stage, SessionStage.preview);
      expect(session.account, isNull);
      session.dispose();
    },
  );

  test('Saving status waits for acknowledgement and logout failures retain account', () async {
    final pending = Completer<void>();
    final journey = LearningJourney(persistIntro: () => pending.future);
    journey.completeIntro();
    expect(journey.saveState, ProgressSaveState.saving);
    pending.complete();
    await Future<void>.delayed(Duration.zero);
    expect(journey.saveState, ProgressSaveState.saved);
    journey.dispose();
    final api = FakeLearningApi()
      ..account = alice
      ..logoutFails = true;
    final session = AppSession(api: api);
    await session.initialize();
    await session.signOut();
    expect(session.stage, SessionStage.signedIn);
    expect(session.account!.id, 'alice');
    expect(session.error, contains('still signed in'));
    session.dispose();
  });

  test(
    'HTTP progress uses versioned enrollment and CSRF-protected requests',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/me')) {
          return http.Response(
            jsonEncode({
              'user': {'id': 'alice', 'display_name': 'Alice'},
              'csrf_token': 'csrf-alice',
              'progress': {'intro_completed': true},
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/enrollments')) {
          return http.Response('{"id":"enrollment-1"}', 201);
        }
        if (request.url.path.endsWith('/progress')) {
          return http.Response('{"intro_completed":true}', 200);
        }
        return http.Response('', 204);
      });
      final api = HttpLearningApi(client: client);
      expect((await api.restore())!.introCompleted, isTrue);
      await api.saveIntro('csrf-alice');
      await api.signOut('csrf-alice');
      expect(requests[1].headers['X-CSRF-Token'], 'csrf-alice');
      expect(
        jsonDecode(requests[1].body)['course_version_id'],
        'motor-control-v1',
      );
      expect(
        requests[2].url.path,
        '/api/v1/enrollments/enrollment-1/lessons/motor-intro-v1/progress',
      );
      expect(jsonDecode(requests[2].body)['checkpoint_answer'], 'motor-driver');
      expect(requests[3].method, 'POST');
      api.close();
    },
  );

  test(
    'Expired authentication cannot be reported as a successful save',
    () async {
      final api = HttpLearningApi(
        client: MockClient((_) async => http.Response('', 401)),
      );
      expect(await api.restore(), isNull);
      await expectLater(
        api.saveIntro('old-token'),
        throwsA(
          isA<ApiFailure>().having((e) => e.sessionExpired, 'expired', true),
        ),
      );
      api.close();
    },
  );
}
