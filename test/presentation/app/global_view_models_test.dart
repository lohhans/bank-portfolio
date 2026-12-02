import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/core/result.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/services/biometric_authenticator.dart';
import 'package:lastro/domain/use_cases/reveal_balance.dart';
import 'package:lastro/domain/use_cases/sync_ledger.dart';
import 'package:lastro/domain/use_cases/watch_sync_status.dart';
import 'package:lastro/presentation/app/balance_visibility_view_model.dart';
import 'package:lastro/presentation/app/sync_status_view_model.dart';

import '../../helpers/fakes.dart';
import '../../helpers/fixed_clock.dart';

void main() {
  final now = DateTime.utc(2026, 11, 30, 15);

  group('SyncStatusViewModel', () {
    late FakeSyncRepository sync;
    late FixedClock clock;

    setUp(() {
      sync = FakeSyncRepository();
      clock = FixedClock(now);
    });

    late FakeNetworkStatus network;

    SyncStatusViewModel build() => SyncStatusViewModel(
      watchSyncStatus: WatchSyncStatus(sync),
      syncLedger: SyncLedger(sync),
      clock: clock,
      networkStatus: network = FakeNetworkStatus(),
    );

    test('retry returns the failure, or null when the sync works', () async {
      final vm = build();
      sync.result = const Err(OfflineFailure());
      expect(await vm.retry(), const OfflineFailure());
      sync.result = const Ok(SyncReport(upserted: 0, discarded: 0));
      expect(await vm.retry(), isNull);
      await vm.close();
    });

    test(
      'losing and regaining the network re-syncs to update the banner',
      () async {
        final vm = build()..start();
        await pumpEventQueue();
        expect(sync.calls, 1);
        network.set(false);
        await pumpEventQueue();
        expect(
          sync.calls,
          2,
          reason: 'sem rede: a tentativa falha e o aviso aparece',
        );
        network.set(false);
        await pumpEventQueue();
        expect(sync.calls, 2, reason: 'mesmo estado não repete');
        network.set(true);
        await pumpEventQueue();
        expect(
          sync.calls,
          3,
          reason: 'rede de volta: sincroniza e o aviso some',
        );
        await vm.close();
      },
    );

    blocTest<SyncStatusViewModel, SyncStatus>(
      'start syncs once and mirrors status',
      build: build,
      act: (vm) async {
        vm.start();
        await pumpEventQueue();
        sync.emit(SyncStatus(lastSyncedAtUtc: now));
        await pumpEventQueue();
      },
      expect: () => [const SyncStatus(), SyncStatus(lastSyncedAtUtc: now)],
      verify: (_) => expect(sync.calls, 1),
    );

    test('resume syncs only when needed', () async {
      final vm = build()..start();
      await pumpEventQueue();
      sync.emit(
        SyncStatus(lastSyncedAtUtc: now.subtract(const Duration(minutes: 1))),
      );
      await pumpEventQueue();
      await vm.onAppResumed();
      expect(sync.calls, 1);
      clock.advance(const Duration(minutes: 5));
      await vm.onAppResumed();
      expect(sync.calls, 2);
      await vm.retry();
      expect(sync.calls, 3);
      await vm.close();
    });
  });

  group('BalanceVisibilityViewModel', () {
    BalanceVisibilityViewModel build(
      FakePreferencesRepository prefs,
      AuthOutcome outcome,
    ) => BalanceVisibilityViewModel(
      preferences: prefs,
      revealBalance: RevealBalance(
        authenticator: FakeBiometricAuthenticator(outcome),
        preferences: prefs,
      ),
    );

    test('starts hidden until the preference is read (fails closed)', () async {
      final prefs = FakePreferencesRepository();
      final vm = build(prefs, AuthOutcome.success);
      expect(vm.state.hidden, isTrue);
      await vm.load();
      expect(vm.state.hidden, isFalse);
      await vm.close();
    });

    test('load reads persisted preference and hide persists', () async {
      final prefs = FakePreferencesRepository()..hidden = true;
      final vm = build(prefs, AuthOutcome.success);
      await vm.load();
      expect(vm.state.hidden, isTrue);
      prefs.hidden = false;
      await vm.hide();
      expect((vm.state.hidden, prefs.hidden), (true, true));
      await vm.close();
    });

    test('reveal success shows the balance', () async {
      final prefs = FakePreferencesRepository()..hidden = true;
      final vm = build(prefs, AuthOutcome.success);
      await vm.load();
      await vm.reveal(reason: 'Exibir saldo');
      expect(vm.state, const BalanceVisibilityState());
      await vm.close();
    });

    test('reveal cancelled keeps hidden and flags failure', () async {
      final prefs = FakePreferencesRepository()..hidden = true;
      final vm = build(prefs, AuthOutcome.cancelledOrFailed);
      await vm.load();
      await vm.reveal(reason: 'Exibir saldo');
      expect(
        vm.state,
        const BalanceVisibilityState(hidden: true, authFailed: true),
      );
      await vm.close();
    });

    test('reveal unavailable shows the balance', () async {
      final prefs = FakePreferencesRepository()..hidden = true;
      final vm = build(prefs, AuthOutcome.unavailable);
      await vm.load();
      await vm.reveal(reason: 'Exibir saldo');
      expect(vm.state.hidden, isFalse);
      expect(const BiometricFailure(), isA<Failure>());
      await vm.close();
    });
  });
}
