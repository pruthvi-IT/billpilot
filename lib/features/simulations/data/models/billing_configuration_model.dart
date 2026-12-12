import '../../domain/entities/billing_configuration.dart';

class BillingConfigurationModel extends BillingConfiguration {
  const BillingConfigurationModel({
    required super.currency,
    required super.recurringPriceMinor,
    required super.billingInterval,
    required super.trialDays,
    required super.discountEnabled,
    required super.discountPercent,
    required super.discountDurationMonths,
    required super.taxEnabled,
    required super.quantity,
  });

  factory BillingConfigurationModel.fromEntity(BillingConfiguration entity) {
    return BillingConfigurationModel(
      currency: entity.currency,
      recurringPriceMinor: entity.recurringPriceMinor,
      billingInterval: entity.billingInterval,
      trialDays: entity.trialDays,
      discountEnabled: entity.discountEnabled,
      discountPercent: entity.discountPercent,
      discountDurationMonths: entity.discountDurationMonths,
      taxEnabled: entity.taxEnabled,
      quantity: entity.quantity,
    );
  }

  factory BillingConfigurationModel.fromJson(Map<String, dynamic> json) {
    return BillingConfigurationModel(
      currency: json['currency'] as String,
      recurringPriceMinor: (json['recurring_price_minor'] as num).toInt(),
      billingInterval: json['billing_interval'] as String,
      trialDays: (json['trial_days'] as num).toInt(),
      discountEnabled: json['discount_enabled'] as bool,
      discountPercent: (json['discount_percent'] as num).toInt(),
      discountDurationMonths: (json['discount_duration_months'] as num).toInt(),
      taxEnabled: json['tax_enabled'] as bool,
      quantity: (json['quantity'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'currency': currency,
      'recurring_price_minor': recurringPriceMinor,
      'billing_interval': billingInterval,
      'trial_days': trialDays,
      'discount_enabled': discountEnabled,
      'discount_percent': discountPercent,
      'discount_duration_months': discountDurationMonths,
      'tax_enabled': taxEnabled,
      'quantity': quantity,
    };
  }
}
