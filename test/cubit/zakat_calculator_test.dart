import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/cubit/zakat_calculator/zakat_calculator_cubit.dart';
import 'package:huda/data/api/metal_price_service.dart';
import 'package:huda/data/zakat/zakat_currencies.dart';
import 'package:huda/data/zakat/zakat_price_snapshot.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OfflinePrices implements MetalPriceSource {
  @override
  Future<MetalPrices> fetch() async => throw StateError('Offline');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> preferences([Map<String, Object> values = const {}]) async {
    SharedPreferences.setMockInitialValues(values);
    await CacheHelper().init();
  }

  ZakatCalculatorLoaded loaded(ZakatCalculatorCubit cubit) =>
      cubit.state as ZakatCalculatorLoaded;

  Future<ZakatCalculatorCubit> offline() async {
    final cubit = ZakatCalculatorCubit(
      priceSource: _OfflinePrices(),
      locales: const [Locale('ar', 'OM')],
    );
    addTearDown(cubit.close);
    await cubit.stream.firstWhere(
      (state) =>
          state is ZakatCalculatorLoaded &&
          state.priceStatus == ZakatPriceStatus.failed,
    );
    return cubit;
  }

  test(
    'first offline launch uses the bundled snapshot in every currency',
    () async {
      await preferences();
      final cubit = await offline();
      expect(loaded(cubit).selectedCurrency, 'OMR');
      expect(loaded(cubit).priceDate, zakatPriceSnapshot.date);
      cubit.updateAssetValue(AssetCategory.cash, 1);
      expect(loaded(cubit).calculation.isZakatDue, isFalse);
      for (final currency in ZakatCurrencies.all) {
        cubit.changeCurrency(currency);
        expect(
          loaded(cubit).goldPricePerGram,
          greaterThan(0),
          reason: currency,
        );
        expect(
          loaded(cubit).silverPricePerGram,
          greaterThan(0),
          reason: currency,
        );
      }
    },
  );

  test(
    'missing prices cannot make zakat due or reuse a previous currency',
    () async {
      await preferences({
        'zakat_currency': 'OMR',
        'zakat_market_prices_v1': jsonEncode(
          MetalPrices(
            date: DateTime(2026, 11, 1),
            gold: const {'usd': 3000},
            silver: const {'usd': 40},
          ).toJson(),
        ),
      });
      final cubit = await offline();
      cubit.updateAssetValue(AssetCategory.cash, 10000);
      expect(loaded(cubit).calculation.isZakatDue, isFalse);
      expect(loaded(cubit).calculation.zakatAmount, 0);
      cubit.changeCurrency('USD');
      expect(
        loaded(cubit).goldPricePerGram,
        closeTo(3000 / gramsPerTroyOunce, 1e-9),
      );
      cubit.changeCurrency('OMR');
      expect(
        loaded(cubit).goldPricePerGram,
        0,
        reason: 'USD cannot be reused as OMR',
      );
      expect(loaded(cubit).calculation.isZakatDue, isFalse);
    },
  );

  test('a zero manual price cannot make zakat due', () async {
    await preferences();
    final cubit = ZakatCalculatorCubit(fetchPrices: false);
    addTearDown(cubit.close);
    cubit.updateGoldPrice(0);
    cubit.updateAssetValue(AssetCategory.cash, 100);
    expect(loaded(cubit).calculation.isZakatDue, isFalse);
    cubit.useMarketPrice(NisabType.gold);
    expect(loaded(cubit).calculation.nisabValue, greaterThan(0));
  });

  test('gold and silver thresholds, exact boundary and debts', () async {
    await preferences();
    final cubit = ZakatCalculatorCubit(fetchPrices: false);
    addTearDown(cubit.close);
    cubit.updateGoldPrice(100);
    cubit.updateSilverPrice(1);
    final goldThreshold = 87.48 * 100;
    cubit.updateAssetValue(AssetCategory.cash, goldThreshold - 0.01);
    expect(loaded(cubit).calculation.isZakatDue, isFalse);
    cubit.updateAssetValue(AssetCategory.cash, goldThreshold);
    expect(loaded(cubit).calculation.isZakatDue, isTrue);
    expect(
      loaded(cubit).calculation.zakatAmount,
      closeTo(goldThreshold / 40, 1e-9),
    );
    cubit.changeNisabType(NisabType.silver);
    expect(loaded(cubit).calculation.nisabValue, 612.36);
    cubit.updateAssetValue(AssetCategory.debts, goldThreshold + 1);
    expect(loaded(cubit).calculation.netAssets, 0);
    expect(loaded(cubit).calculation.isZakatDue, isFalse);
    cubit.changeCurrency('OMR');
    expect(loaded(cubit).goldIsManual, isFalse);
    expect(loaded(cubit).silverIsManual, isFalse);
    expect(
      loaded(cubit).silverPricePerGram,
      zakatPriceSnapshot.silverPerGram('OMR'),
    );
  });
}
