import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/notifications/local_notifications_host.dart';
import 'package:noa/features/app_update/domain/app_update_notifications.dart';

void main() {
  final now = DateTime(2026, 12, 19, 15, 30);

  test('versão nova notifica agora e lembra em 3 e 7 dias, às 10h', () {
    final plan = planAppUpdateNotifications(
      offerBuild: 24,
      required: false,
      notified: null,
      now: now,
    );
    expect(plan.notifyNow, isTrue);
    expect(plan.notified?.build, 24);
    expect(plan.reminders, [
      DateTime(2026, 12, 22, 10),
      DateTime(2026, 12, 26, 10),
    ]);
  });

  test('mesma versão não notifica de novo e não escorrega os lembretes', () {
    final plan = planAppUpdateNotifications(
      offerBuild: 24,
      required: false,
      notified: AppUpdateNotified(build: 24, at: now),
      now: DateTime(2026, 12, 23, 9),
    );
    expect(plan.notifyNow, isFalse);
    expect(plan.reminders, [DateTime(2026, 12, 26, 10)]);
  });

  test('build mais novo que o avisado notifica de novo', () {
    final plan = planAppUpdateNotifications(
      offerBuild: 25,
      required: false,
      notified: AppUpdateNotified(build: 24, at: now),
      now: DateTime(2026, 12, 23, 9),
    );
    expect(plan.notifyNow, isTrue);
    expect(plan.reminders.first, DateTime(2026, 12, 26, 10));
  });

  test('versão obrigatória lembra nos três dias seguintes', () {
    final plan = planAppUpdateNotifications(
      offerBuild: 24,
      required: true,
      notified: null,
      now: now,
    );
    expect(plan.reminders, [
      DateTime(2026, 12, 20, 10),
      DateTime(2026, 12, 21, 10),
      DateTime(2026, 12, 22, 10),
    ]);
  });

  test('sem versão a avisar, nada notifica e os lembretes saem', () {
    final plan = planAppUpdateNotifications(
      offerBuild: null,
      required: false,
      notified: AppUpdateNotified(build: 24, at: now),
      now: now,
    );
    expect(plan.notifyNow, isFalse);
    expect(plan.reminders, isEmpty);
  });

  test('o toque lê só endereço https do payload', () {
    expect(
      LocalNotificationsHost.urlFromPayload(
        '{"kind":"appUpdate","url":"https://goobinexe.github.io/prism-site/lumen"}',
      ),
      'https://goobinexe.github.io/prism-site/lumen',
    );
    expect(
      LocalNotificationsHost.urlFromPayload(
        '{"kind":"appUpdate","url":"http://exemplo.com"}',
      ),
      isNull,
    );
    expect(
      LocalNotificationsHost.kindFromPayload('{"kind":"appUpdate"}'),
      'appUpdate',
    );
  });
}
