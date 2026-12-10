import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:blueprint_app/core/theme/app_theme.dart';
import 'package:blueprint_app/features/ads/application/ad_frequency_cap.dart';
import 'package:blueprint_app/features/ads/application/ads_controller.dart';
import 'package:blueprint_app/features/ads/application/ads_enabled_provider.dart';
import 'package:blueprint_app/features/ads/application/ads_settings.dart';
import 'package:blueprint_app/features/ads/domain/ad_banner_handle.dart';
import 'package:blueprint_app/features/ads/domain/ad_format.dart';
import 'package:blueprint_app/features/ads/domain/ad_unit_ids.dart';
import 'package:blueprint_app/features/ads/presentation/ad_banner.dart';
import 'package:blueprint_app/l10n/generated/app_localizations.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/mocks.dart';

const _bannerId = 'ca-app-pub-3940256099942544/9214589741';

const _settings = AdsSettings(
  enabled: true,
  useLiveIds: false,
  platform: AdPlatform.android,
  requestEeaDebugGeography: false,
  unitIds: AdUnitIds({}),
);

void main() {
  late MockAdsRepository repository;

  setUp(() {
    repository = MockAdsRepository();
  });

  /// A real controller over the mock repository, reading the overridden
  /// adsEnabledProvider at call time.
  Override controllerOverride() => adsControllerProvider.overrideWith(
    (ref) => AdsController(
      repository: repository,
      isEnabled: (format) => ref.read(adsEnabledProvider(format)),
      unitId: _settings.unitId,
      cap: AdFrequencyCap(minInterval: () => Duration.zero),
    ),
  );

  Widget app({required bool enabled, Widget? child}) {
    return ProviderScope(
      overrides: [
        adsEnabledProvider(AdFormat.banner).overrideWithValue(enabled),
        controllerOverride(),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        theme: AppTheme.lightTheme,
        home: Scaffold(body: child ?? const AdBanner()),
      ),
    );
  }

  void stubLoad(AdBannerHandle? handle) {
    when(
      () => repository.loadBanner(
        adUnitId: any(named: 'adUnitId'),
        width: any(named: 'width'),
      ),
    ).thenAnswer((_) async => handle);
  }

  testWidgets('Given ads disabled, When built, Then nothing shows and '
      'loadBanner is never called', (tester) async {
    await tester.pumpWidget(app(enabled: false));
    await tester.pumpAndSettle();

    expect(find.text('fake-banner'), findsNothing);
    verifyNever(
      () => repository.loadBanner(
        adUnitId: any(named: 'adUnitId'),
        width: any(named: 'width'),
      ),
    );
  });

  testWidgets('Given ads enabled, When built, Then loadBanner gets the test '
      'unit id and the banner shows', (tester) async {
    stubLoad(FakeAdBannerHandle());

    await tester.pumpWidget(app(enabled: true));
    await tester.pumpAndSettle();

    verify(
      () => repository.loadBanner(
        adUnitId: _bannerId,
        width: any(named: 'width'),
      ),
    ).called(1);
    expect(find.text('fake-banner'), findsOneWidget);
  });

  testWidgets('Given loadBanner returns null, When built, Then nothing shows '
      'and the size is zero', (tester) async {
    stubLoad(null);

    await tester.pumpWidget(app(enabled: true));
    await tester.pumpAndSettle();

    expect(find.text('fake-banner'), findsNothing);
    expect(tester.getSize(find.byType(AdBanner)), Size.zero);
  });

  testWidgets('Given a loaded banner, When unmounted, Then the handle is '
      'disposed', (tester) async {
    final handle = FakeAdBannerHandle();
    stubLoad(handle);
    await tester.pumpWidget(app(enabled: true));
    await tester.pumpAndSettle();

    await tester.pumpWidget(app(enabled: true, child: const Text('other')));
    await tester.pumpAndSettle();

    expect(handle.disposed, isTrue);
  });

  testWidgets('Given a loaded banner, When ads turn off, Then the handle is '
      'disposed and the banner is gone', (tester) async {
    final handle = FakeAdBannerHandle();
    stubLoad(handle);
    await tester.pumpWidget(app(enabled: true));
    await tester.pumpAndSettle();
    expect(find.text('fake-banner'), findsOneWidget);

    await tester.pumpWidget(app(enabled: false));
    await tester.pumpAndSettle();

    expect(handle.disposed, isTrue);
    expect(find.text('fake-banner'), findsNothing);
  });

  testWidgets('Given a load in flight, When unmounted before it completes, '
      'Then the late handle is disposed without error', (tester) async {
    final handle = FakeAdBannerHandle();
    final completer = Completer<AdBannerHandle?>();
    when(
      () => repository.loadBanner(
        adUnitId: any(named: 'adUnitId'),
        width: any(named: 'width'),
      ),
    ).thenAnswer((_) => completer.future);
    await tester.pumpWidget(app(enabled: true));
    await tester.pump();

    await tester.pumpWidget(app(enabled: true, child: const Text('other')));
    completer.complete(handle);
    await tester.pumpAndSettle();

    expect(handle.disposed, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Given a load in flight, When ads turn off before it completes, '
      'Then the returned handle is disposed and nothing renders', (
    tester,
  ) async {
    final handle = FakeAdBannerHandle();
    final completer = Completer<AdBannerHandle?>();
    when(
      () => repository.loadBanner(
        adUnitId: any(named: 'adUnitId'),
        width: any(named: 'width'),
      ),
    ).thenAnswer((_) => completer.future);
    await tester.pumpWidget(app(enabled: true));
    await tester.pump();

    await tester.pumpWidget(app(enabled: false));
    completer.complete(handle);
    await tester.pumpAndSettle();

    expect(handle.disposed, isTrue);
    expect(find.text('fake-banner'), findsNothing);
  });

  testWidgets('Given ads turned off while loading, When they turn back on, '
      'Then exactly one fresh load happens and the banner shows', (
    tester,
  ) async {
    final stale = FakeAdBannerHandle();
    final fresh = FakeAdBannerHandle();
    final first = Completer<AdBannerHandle?>();
    var calls = 0;
    when(
      () => repository.loadBanner(
        adUnitId: any(named: 'adUnitId'),
        width: any(named: 'width'),
      ),
    ).thenAnswer((_) {
      calls++;
      return calls == 1 ? first.future : Future.value(fresh);
    });
    await tester.pumpWidget(app(enabled: true));
    await tester.pump();
    await tester.pumpWidget(app(enabled: false));
    first.complete(stale);
    await tester.pumpAndSettle();

    await tester.pumpWidget(app(enabled: true));
    await tester.pumpAndSettle();

    expect(calls, 2);
    expect(stale.disposed, isTrue);
    expect(fresh.disposed, isFalse);
    expect(find.text('fake-banner'), findsOneWidget);
  });

  testWidgets('Given ads turn off between scheduling and the post-frame '
      'callback, When it runs, Then no banner is requested', (tester) async {
    stubLoad(FakeAdBannerHandle());
    final flag = StateProvider<bool>((ref) => true);
    final container = ProviderContainer(
      overrides: [
        controllerOverride(),
        adsEnabledProvider(
          AdFormat.banner,
        ).overrideWith((ref) => ref.watch(flag)),
      ],
    );
    addTearDown(container.dispose);
    // Registered before the banner's own callback, so it runs first.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => container.read(flag.notifier).state = false,
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: AdBanner()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    verifyNever(
      () => repository.loadBanner(
        adUnitId: any(named: 'adUnitId'),
        width: any(named: 'width'),
      ),
    );
  });
}
