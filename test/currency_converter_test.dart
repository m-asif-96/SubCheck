import 'package:flutter_test/flutter_test.dart';
import 'package:sub_check/src/core/models/subscription_model.dart';
import 'package:sub_check/src/core/utils/currency_converter.dart';

void main() {
  group('CurrencyConverter Tests', () {
    test('Same currency conversion returns exact amount', () {
      final result = CurrencyConverter.convert(amount: 100.0, from: 'USD', to: 'USD');
      expect(result, 100.0);

      final pkr = CurrencyConverter.convert(amount: 1500.0, from: 'PKR', to: 'PKR');
      expect(pkr, 1500.0);
    });

    test('Zero amount conversion returns 0.0', () {
      final result = CurrencyConverter.convert(amount: 0.0, from: 'USD', to: 'PKR');
      expect(result, 0.0);
    });

    test('USD to PKR conversion uses correct rate (1 USD = 279 PKR)', () {
      final pkrAmount = CurrencyConverter.convert(amount: 10.0, from: 'USD', to: 'PKR');
      expect(pkrAmount, 2790.0);
    });

    test('PKR to USD conversion converts correctly', () {
      final usdAmount = CurrencyConverter.convert(amount: 2790.0, from: 'PKR', to: 'USD');
      expect(usdAmount, closeTo(10.0, 0.01));
    });

    test('EUR to PKR cross-currency conversion calculates properly', () {
      // 1 USD = 0.92 EUR => 1 EUR = (1/0.92) USD => * 279 PKR
      final result = CurrencyConverter.convert(amount: 10.0, from: 'EUR', to: 'PKR');
      final expected = (10.0 / 0.92) * 279.0;
      expect(result, closeTo(expected, 0.01));
    });

    test('getSymbol returns correct symbols', () {
      expect(CurrencyConverter.getSymbol('USD'), '\$');
      expect(CurrencyConverter.getSymbol('EUR'), '€');
      expect(CurrencyConverter.getSymbol('GBP'), '£');
      expect(CurrencyConverter.getSymbol('PKR'), '₨');
      expect(CurrencyConverter.getSymbol('UNKNOWN'), 'UNKNOWN');
    });
  });

  group('SubscriptionModel Currency Conversion Tests', () {
    test('monthlyEquivalentIn converts subscription into target currency', () {
      final sub = SubscriptionModel(
        id: 'sub_netflix',
        name: 'Netflix US',
        price: 15.0,
        currency: 'USD',
        currencySymbol: '\$',
        billingCycle: BillingCycle.monthly,
        nextPaymentDate: DateTime(2026, 12, 1),
        category: SubscriptionCategory.entertainment,
      );

      // In USD
      expect(sub.monthlyEquivalentIn('USD'), 15.0);

      // In PKR (15 * 279 = 4185)
      expect(sub.monthlyEquivalentIn('PKR'), 4185.0);

      // Yearly in PKR (4185 * 12 = 50220)
      expect(sub.yearlyEquivalentIn('PKR'), 50220.0);
    });
  });
}
