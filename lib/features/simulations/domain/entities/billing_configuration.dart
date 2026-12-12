import 'package:equatable/equatable.dart';

class BillingConfiguration extends Equatable {
  const BillingConfiguration({
    this.currency = 'USD',
    required this.recurringPriceMinor,
    this.billingInterval = 'month',
    required this.trialDays,
    required this.discountEnabled,
    required this.discountPercent,
    required this.discountDurationMonths,
    this.taxEnabled = false,
    this.quantity = 1,
  });

  final String currency;
  final int recurringPriceMinor;
  final String billingInterval;
  final int trialDays;
  final bool discountEnabled;
  final int discountPercent;
  final int discountDurationMonths;
  final bool taxEnabled;
  final int quantity;

  static const BillingConfiguration cloudDeskDefault = BillingConfiguration(
    currency: 'USD',
    recurringPriceMinor: 2900,
    billingInterval: 'month',
    trialDays: 14,
    discountEnabled: false,
    discountPercent: 0,
    discountDurationMonths: 0,
    taxEnabled: false,
    quantity: 1,
  );

  @override
  List<Object?> get props => [
    currency,
    recurringPriceMinor,
    billingInterval,
    trialDays,
    discountEnabled,
    discountPercent,
    discountDurationMonths,
    taxEnabled,
    quantity,
  ];
}
