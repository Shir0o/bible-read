import 'dart:async';

import 'package:bible_read/services/web_count_service.dart';
import 'package:bible_read/theme/breakpoints.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Auth extends Fake implements FirebaseAuth {
  final events = StreamController<User?>();

  @override
  Stream<User?> idTokenChanges() => events.stream;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> sent;
  var now = DateTime.utc(2027, 1, 4, 9);

  WebCountService service({bool asksNotToBeTracked = false}) => WebCountService(
        send: (count) async => sent.add(count),
        asksNotToBeTracked: () => asksNotToBeTracked,
        now: () => now,
      );

  setUp(() {
    sent = [];
    now = DateTime.utc(2027, 1, 4, 9);
    SharedPreferences.setMockInitialValues({});
    Breakpoints.debugWeb = true;
  });
  tearDown(() => Breakpoints.debugWeb = null);

  test('counts a visit once a day per browser', () async {
    await service().addOncePerDay(WebCount.visits);
    await service().addOncePerDay(WebCount.visits);
    expect(sent, ['visits']);

    await service().addOncePerDay(WebCount.inviteVisits);
    now = DateTime.utc(2027, 1, 5, 0, 1);
    await service().addOncePerDay(WebCount.visits);
    expect(sent, ['visits', 'inviteVisits', 'visits']);
  });

  test('sends nothing in the phone apps', () async {
    Breakpoints.debugWeb = false;
    await service().add(WebCount.guestStarts);
    await service().addOncePerDay(WebCount.visits);
    expect(sent, isEmpty);
  });

  test('sends nothing when the browser asks not to be tracked', () async {
    final quiet = service(asksNotToBeTracked: true);
    await quiet.add(WebCount.guestStarts);
    await quiet.addOncePerDay(WebCount.visits);
    expect(sent, isEmpty);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });

  test('never throws when the count cannot be sent', () async {
    final failing = WebCountService(send: (_) => throw Exception('offline'));
    await expectLater(failing.add(WebCount.accounts), completes);
  });

  group('accounts', () {
    late _Auth auth;
    late StreamSubscription<User?> sub;

    User guest(String uid) => MockUser(uid: uid, isAnonymous: true);
    User account(String uid, {Duration sinceCreated = Duration.zero}) =>
        MockUser(
          uid: uid,
          metadata: UserMetadata(
            1000000,
            1000000 + sinceCreated.inMilliseconds,
          ),
        );

    setUp(() {
      auth = _Auth();
      sub = service().watchAccounts(auth);
    });
    tearDown(() => sub.cancel());

    Future<void> emit(List<User?> users) async {
      users.forEach(auth.events.add);
      await pumpEventQueue();
    }

    test('counts a new account once', () async {
      await emit([null, account('a'), account('a')]);
      expect(sent, ['accounts']);
    });

    test('counts a guest who makes an account, once', () async {
      await emit([guest('g'), guest('g'), account('g'), account('g')]);
      expect(sent, ['accounts']);
    });

    test('does not count a session restored on opening the page', () async {
      await emit([account('a'), account('a')]);
      expect(sent, isEmpty);
    });

    test('does not count logging in, as a visitor or a guest', () async {
      const old = Duration(days: 3);
      await emit([null, account('a', sinceCreated: old)]);
      await emit([null, guest('g'), account('b', sinceCreated: old)]);
      expect(sent, isEmpty);
    });
  });
}
