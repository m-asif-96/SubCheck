class CurrencyConverter {
  /// Default offline exchange rates anchored to 1 USD.
  /// Works 100% offline with zero network latency.
  static const Map<String, double> defaultRatesToUsd = {
    'USD': 1.0,      // US Dollar (Anchor)
    'EUR': 0.92,     // Euro (1 USD = 0.92 EUR)
    'GBP': 0.79,     // British Pound (1 USD = 0.79 GBP)
    'CAD': 1.36,     // Canadian Dollar (1 USD = 1.36 CAD)
    'AUD': 1.52,     // Australian Dollar (1 USD = 1.52 AUD)
    'JPY': 155.0,    // Japanese Yen (1 USD = 155 JPY)
    'INR': 84.5,     // Indian Rupee (1 USD = 84.5 INR)
    'PKR': 279.0,    // Pakistani Rupee (1 USD = 279 PKR)
  };

  /// Currency code to standard display symbol mapping
  static const Map<String, String> currencySymbols = {
    'USD': '\$',
    'EUR': '€',
    'GBP': '£',
    'CAD': 'C\$',
    'AUD': 'A\$',
    'JPY': '¥',
    'INR': '₹',
    'PKR': '₨',
  };

  /// Supported currencies info list
  static const List<Map<String, String>> supportedCurrencies = [
    {'code': 'USD', 'symbol': '\$', 'name': 'US Dollar'},
    {'code': 'EUR', 'symbol': '€', 'name': 'Euro'},
    {'code': 'GBP', 'symbol': '£', 'name': 'British Pound'},
    {'code': 'CAD', 'symbol': 'C\$', 'name': 'Canadian Dollar'},
    {'code': 'AUD', 'symbol': 'A\$', 'name': 'Australian Dollar'},
    {'code': 'JPY', 'symbol': '¥', 'name': 'Japanese Yen'},
    {'code': 'INR', 'symbol': '₹', 'name': 'Indian Rupee'},
    {'code': 'PKR', 'symbol': '₨', 'name': 'Pakistani Rupee'},
  ];

  /// Converts [amount] from currency [from] to currency [to].
  /// If either currency is missing, falls back cleanly to 1.0 rate.
  static double convert({
    required double amount,
    required String from,
    required String to,
    Map<String, double>? customRates,
  }) {
    if (amount == 0) return 0.0;
    final fromUpper = from.toUpperCase().trim();
    final toUpper = to.toUpperCase().trim();

    if (fromUpper == toUpper) return amount;

    final rates = customRates ?? defaultRatesToUsd;
    final fromRate = rates[fromUpper] ?? 1.0;
    final toRate = rates[toUpper] ?? 1.0;

    // Convert from original currency to USD base, then to target currency
    final amountInUsd = amount / fromRate;
    return amountInUsd * toRate;
  }

  /// Returns the currency symbol for [code], or [code] if not found.
  static String getSymbol(String code) {
    return currencySymbols[code.toUpperCase().trim()] ?? code;
  }
}
