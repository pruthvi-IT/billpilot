import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../models/billing_models.dart';

abstract interface class BillingRemoteDataSource {
  Future<BillingConfigInfoModel> validateConfiguration();

  Future<UsageSummaryInfoModel> listUsageEvents({
    int limit = 50,
    int offset = 0,
  });

  Future<InvoicePreviewInfoModel> getInvoicePreview();

  Future<BillingInvoiceListInfoModel> listInvoices({
    bool syncFromStripe = true,
  });

  Future<BillingInvoiceItemModel> getInvoice(String stripeInvoiceId);

  Future<BillingInvoiceItemModel> getOrPreparePayableInvoice();
}

class BillingRemoteDataSourceImpl implements BillingRemoteDataSource {
  BillingRemoteDataSourceImpl({required Dio dio}) : _dio = dio;

  final Dio _dio;

  @override
  Future<BillingConfigInfoModel> validateConfiguration() async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.billingValidate,
    );
    return BillingConfigInfoModel.fromJson(response.data!);
  }

  @override
  Future<UsageSummaryInfoModel> listUsageEvents({
    int limit = 50,
    int offset = 0,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.billingUsage,
      queryParameters: {'limit': limit, 'offset': offset},
    );
    return UsageSummaryInfoModel.fromJson(response.data!);
  }

  @override
  Future<InvoicePreviewInfoModel> getInvoicePreview() async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.billingInvoicePreview,
    );
    return InvoicePreviewInfoModel.fromJson(response.data!);
  }

  @override
  Future<BillingInvoiceListInfoModel> listInvoices({
    bool syncFromStripe = true,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.billingInvoices,
      queryParameters: {'sync': syncFromStripe},
    );
    return BillingInvoiceListInfoModel.fromJson(response.data!);
  }

  @override
  Future<BillingInvoiceItemModel> getInvoice(String stripeInvoiceId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.billingInvoiceById(stripeInvoiceId),
    );
    return BillingInvoiceItemModel.fromJson(response.data!);
  }

  @override
  Future<BillingInvoiceItemModel> getOrPreparePayableInvoice() async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.billingPayableInvoice,
    );
    return BillingInvoiceItemModel.fromJson(response.data!);
  }
}
