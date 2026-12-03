import 'package:flutter/material.dart';
import 'package:sub_check/src/core/constants/app_colors.dart';
import 'package:sub_check/src/core/utils/currency_converter.dart';

enum BillingCycle {
  weekly('Weekly', 'wk'),
  monthly('Monthly', 'mo'),
  yearly('Yearly', 'yr'),
  custom('Custom', 'custom');

  final String label;
  final String shortLabel;
  const BillingCycle(this.label, this.shortLabel);

  static BillingCycle fromString(String value) {
    return BillingCycle.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => BillingCycle.monthly,
    );
  }

  /// Advances a [date] by this billing cycle.
  /// Handles month-end date clamping (e.g. Jan 31 -> Feb 28/29) and leap years.
  /// [anchorDay] is the intended day of month, so a clamped date returns to it
  /// (Jan 31 -> Feb 28 -> Mar 31). Day arithmetic is calendar based, which keeps
  /// the time of day stable across daylight saving changes.
  DateTime advance(DateTime date, {int? anchorDay}) {
    switch (this) {
      case BillingCycle.weekly:
        return _at(date, date.year, date.month, date.day + 7);
      case BillingCycle.monthly:
        return _inMonth(date, date.year, date.month + 1, anchorDay ?? date.day);
      case BillingCycle.yearly:
        return _inMonth(date, date.year + 1, date.month, anchorDay ?? date.day);
      case BillingCycle.custom:
        return _at(date, date.year, date.month, date.day + 30);
    }
  }

  static DateTime _inMonth(DateTime time, int year, int month, int day) {
    final lastDay = DateTime(year, month + 1, 0).day;
    return _at(time, year, month, day > lastDay ? lastDay : day);
  }

  static DateTime _at(DateTime time, int year, int month, int day) =>
      DateTime(year, month, day, time.hour, time.minute, time.second, time.millisecond);
}

enum SubscriptionCategory {
  entertainment('Entertainment', Icons.movie_filter_rounded, AppColors.pink),
  music('Music', Icons.music_note_rounded, AppColors.accent),
  productivity('Productivity', Icons.laptop_mac_rounded, AppColors.primary),
  cloud('Cloud', Icons.cloud_queue_rounded, AppColors.cyan),
  shopping('Shopping', Icons.shopping_bag_outlined, AppColors.warning),
  other('Other', Icons.category_outlined, AppColors.purple);

  final String label;
  final IconData icon;
  final Color color;

  const SubscriptionCategory(this.label, this.icon, this.color);

  static SubscriptionCategory fromString(String value) {
    return SubscriptionCategory.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => SubscriptionCategory.other,
    );
  }
}

class SubscriptionModel {
  final String id;
  final String name;
  final double price;
  final String currency;
  final String currencySymbol;
  final BillingCycle billingCycle;
  final DateTime nextPaymentDate;

  /// Intended day of month for monthly/yearly billing. Null until the date is
  /// first advanced, in which case the day of [nextPaymentDate] applies.
  final int? billingDay;
  final SubscriptionCategory category;
  final String? notes;
  final bool isActive;
  final bool reminderEnabled;
  final int? reminderDaysBefore;
  final String? brandColorHex;

  const SubscriptionModel({
    required this.id,
    required this.name,
    required this.price,
    this.currency = 'USD',
    this.currencySymbol = '\$',
    required this.billingCycle,
    required this.nextPaymentDate,
    this.billingDay,
    required this.category,
    this.notes,
    this.isActive = true,
    this.reminderEnabled = true,
    this.reminderDaysBefore = 2,
    this.brandColorHex,
  });

  int get anchorDay => billingDay ?? nextPaymentDate.day;

  /// Monthly equivalent spend
  double get monthlyEquivalent {
    switch (billingCycle) {
      case BillingCycle.weekly:
        return (price * 52) / 12;
      case BillingCycle.monthly:
        return price;
      case BillingCycle.yearly:
        return price / 12;
      case BillingCycle.custom:
        return price;
    }
  }

  /// Yearly equivalent spend
  double get yearlyEquivalent => monthlyEquivalent * 12;

  /// Monthly equivalent spend converted to a specific [targetCurrency] (e.g. app default)
  double monthlyEquivalentIn(String targetCurrency) {
    return CurrencyConverter.convert(
      amount: monthlyEquivalent,
      from: currency,
      to: targetCurrency,
    );
  }

  /// Yearly equivalent spend converted to a specific [targetCurrency]
  double yearlyEquivalentIn(String targetCurrency) {
    return monthlyEquivalentIn(targetCurrency) * 12;
  }

  /// Days remaining until payment
  int get daysUntilPayment {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return calendarDaysBetween(today, nextPaymentDate);
  }

  /// Whole calendar days from [from] to [to], unaffected by daylight saving.
  static int calendarDaysBetween(DateTime from, DateTime to) =>
      DateTime.utc(to.year, to.month, to.day)
          .difference(DateTime.utc(from.year, from.month, from.day))
          .inDays;

  bool get isDueSoon => daysUntilPayment >= 0 && daysUntilPayment <= 7;
  bool get isDueToday => daysUntilPayment == 0;
  bool get isOverdue => daysUntilPayment < 0;

  /// Whether this subscription's billing date has passed and requires auto-renewal rollover.
  bool needsRollover({DateTime? targetDate}) {
    if (!isActive) return false;
    final now = targetDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final paymentDay = DateTime(nextPaymentDate.year, nextPaymentDate.month, nextPaymentDate.day);
    return paymentDay.isBefore(today);
  }

  /// Calculates the next upcoming billing date that is on or after [targetDate] (defaults to today).
  /// If the current [nextPaymentDate] is already in the future or today, returns it as is.
  DateTime calculateRolledOverDate({DateTime? targetDate}) {
    final now = targetDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var current = nextPaymentDate;

    final currentDay = DateTime(current.year, current.month, current.day);
    if (!currentDay.isBefore(today)) {
      return current;
    }

    int iterations = 0;
    while (DateTime(current.year, current.month, current.day).isBefore(today) && iterations < 500) {
      current = billingCycle.advance(current, anchorDay: anchorDay);
      iterations++;
    }
    return current;
  }

  /// Returns a copy of this subscription with [nextPaymentDate] rolled over to the current/upcoming cycle.
  SubscriptionModel withRolledOverDate({DateTime? targetDate}) {
    final rolled = calculateRolledOverDate(targetDate: targetDate);
    if (rolled == nextPaymentDate) return this;
    return copyWith(nextPaymentDate: rolled, billingDay: anchorDay);
  }

  /// Manually advances the subscription by 1 billing cycle (e.g. "Mark as Paid").
  SubscriptionModel advanceCycle({DateTime? targetDate}) {
    final base = needsRollover(targetDate: targetDate)
        ? calculateRolledOverDate(targetDate: targetDate)
        : nextPaymentDate;
    final nextDate = billingCycle.advance(base, anchorDay: anchorDay);
    return copyWith(nextPaymentDate: nextDate, billingDay: anchorDay);
  }

  SubscriptionModel copyWith({
    String? id,
    String? name,
    double? price,
    String? currency,
    String? currencySymbol,
    BillingCycle? billingCycle,
    DateTime? nextPaymentDate,
    int? billingDay,
    SubscriptionCategory? category,
    String? notes,
    bool? isActive,
    bool? reminderEnabled,
    int? reminderDaysBefore,
    String? brandColorHex,
  }) {
    return SubscriptionModel(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      currency: currency ?? this.currency,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      billingCycle: billingCycle ?? this.billingCycle,
      nextPaymentDate: nextPaymentDate ?? this.nextPaymentDate,
      billingDay: billingDay ?? this.billingDay,
      category: category ?? this.category,
      notes: notes ?? this.notes,
      isActive: isActive ?? this.isActive,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderDaysBefore: reminderDaysBefore ?? this.reminderDaysBefore,
      brandColorHex: brandColorHex ?? this.brandColorHex,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'price': price,
      'currency': currency,
      'currencySymbol': currencySymbol,
      'billingCycle': billingCycle.name,
      'nextPaymentDate': nextPaymentDate.toIso8601String(),
      'billingDay': billingDay,
      'category': category.name,
      'notes': notes,
      'isActive': isActive,
      'reminderEnabled': reminderEnabled,
      'reminderDaysBefore': reminderDaysBefore,
      'brandColorHex': brandColorHex,
    };
  }

  factory SubscriptionModel.fromJson(Map<String, dynamic> json) {
    return SubscriptionModel(
      id: json['id'] as String,
      name: json['name'] as String,
      price: (json['price'] as num).toDouble(),
      currency: json['currency'] as String? ?? 'USD',
      currencySymbol: json['currencySymbol'] as String? ?? '\$',
      billingCycle: BillingCycle.fromString(json['billingCycle'] as String? ?? 'monthly'),
      nextPaymentDate: DateTime.parse(json['nextPaymentDate'] as String),
      billingDay: json['billingDay'] as int?,
      category: SubscriptionCategory.fromString(json['category'] as String? ?? 'other'),
      notes: json['notes'] as String?,
      isActive: json['isActive'] as bool? ?? true,
      reminderEnabled: json['reminderEnabled'] as bool? ?? true,
      reminderDaysBefore: json['reminderDaysBefore'] as int? ?? 2,
      brandColorHex: json['brandColorHex'] as String?,
    );
  }
}
