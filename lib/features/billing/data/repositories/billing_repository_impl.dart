import 'package:dio/dio.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/network/error_mapper.dart';
import '../../domain/repositories/billing_repository.dart';
import '../datasources/billing_remote_datasource.dart';

class BillingRepositoryImpl implements BillingRepository {
  BillingRepositoryImpl({required BillingRemoteDataSource remoteDataSource})
    : _remoteDataSource = remoteDataSource;

  final BillingRemoteDataSource _remoteDataSource;

  @override
  Future<BillingConfigResult> validateConfiguration() async {
    try {
      final config = await _remoteDataSource.validateConfiguration();
      return (config: config, failure: null);
    } on DioException catch (e) {
      return (config: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (config: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<UsageSummaryResult> listUsageEvents({
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final summary = await _remoteDataSource.listUsageEvents(
        limit: limit,
        offset: offset,
      );
      return (summary: summary, failure: null);
    } on DioException catch (e) {
      return (summary: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (summary: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<InvoicePreviewResult> getInvoicePreview() async {
    try {
      final preview = await _remoteDataSource.getInvoicePreview();
      return (preview: preview, failure: null);
    } on DioException catch (e) {
      return (preview: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (preview: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<BillingInvoiceListResult> listInvoices({
    bool syncFromStripe = true,
  }) async {
    try {
      final invoices = await _remoteDataSource.listInvoices(
        syncFromStripe: syncFromStripe,
      );
      return (invoices: invoices, failure: null);
    } on DioException catch (e) {
      return (invoices: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (invoices: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<BillingInvoiceResult> getInvoice(String stripeInvoiceId) async {
    try {
      final invoice = await _remoteDataSource.getInvoice(stripeInvoiceId);
      return (invoice: invoice, failure: null);
    } on DioException catch (e) {
      return (invoice: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (invoice: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<BillingInvoiceResult> getOrPreparePayableInvoice() async {
    try {
      final invoice = await _remoteDataSource.getOrPreparePayableInvoice();
      return (invoice: invoice, failure: null);
    } on DioException catch (e) {
      return (invoice: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (invoice: null, failure: UnknownFailure(message: e.toString()));
    }
  }
}
