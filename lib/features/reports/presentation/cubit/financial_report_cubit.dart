import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../simulations/domain/entities/billing_configuration.dart';
import '../../../simulations/domain/entities/test_suite.dart';
import '../../../simulations/domain/repositories/execution_repository.dart';
import '../../../simulations/domain/repositories/simulation_repository.dart';
import '../../domain/entities/financial_report.dart';
import '../../domain/repositories/reports_repository.dart';
import 'financial_report_state.dart';

class FinancialReportCubit extends Cubit<FinancialReportState> {
  FinancialReportCubit({
    required ReportsRepository reportsRepository,
    required ExecutionRepository executionRepository,
    required SimulationRepository simulationRepository,
  }) : _reportsRepository = reportsRepository,
       _executionRepository = executionRepository,
       _simulationRepository = simulationRepository,
       super(const FinancialReportInitial());

  final ReportsRepository _reportsRepository;
  final ExecutionRepository _executionRepository;
  final SimulationRepository _simulationRepository;

  Future<void> loadReport(String executionId) async {
    if (state is FinancialReportLoading) {
      return;
    }
    emit(const FinancialReportLoading());

    final reportFuture = _reportsRepository.getExecutionReport(executionId);
    final execFuture = _executionRepository.getExecution(executionId);
    final usageFuture = _executionRepository.getExecutionUsage(executionId);

    final reportRes = await reportFuture;
    final execRes = await execFuture;
    final usageRes = await usageFuture;

    if (isClosed) {
      return;
    }

    if (reportRes.failure != null) {
      emit(FinancialReportError(message: reportRes.failure!.message));
      return;
    }

    emit(
      FinancialReportLoaded(
        report: reportRes.report!,
        execution: execRes.execution,
        usage: usageRes.usage,
      ),
    );
  }

  Future<TestSuite?> createCorrectedDraft({
    required BillingConfiguration correctedConfig,
  }) async {
    final current = state;
    if (current is! FinancialReportLoaded || current.isCreatingCorrectedDraft) {
      return null;
    }

    final execution = current.execution;
    if (execution == null) {
      emit(
        current.copyWith(
          actionError:
              'Execution snapshot is unavailable to prepare a corrected draft.',
        ),
      );
      return null;
    }

    final snapshot = execution.inputSnapshot;
    var projectId = snapshot['project_id'] as String?;
    var billingPolicy = snapshot['billing_policy'] as String?;
    final originalName =
        snapshot['test_suite_name'] as String? ?? current.report.testSuiteName;

    if (projectId == null || billingPolicy == null) {
      final suiteRes = await _simulationRepository.getTestSuite(
        execution.testSuiteId,
      );
      if (suiteRes.suite != null) {
        projectId ??= suiteRes.suite!.projectId;
        billingPolicy ??= suiteRes.suite!.billingPolicy;
      }
    }

    if (projectId == null || billingPolicy == null) {
      emit(
        current.copyWith(
          actionError:
              'Original project or billing policy could not be resolved.',
        ),
      );
      return null;
    }

    emit(
      current.copyWith(
        isCreatingCorrectedDraft: true,
        clearActionError: true,
        clearCreatedSuite: true,
      ),
    );

    final correctedName = '$originalName (Corrected)';
    final createRes = await _simulationRepository.createTestSuite(
      projectId: projectId,
      name: correctedName.length > 150
          ? correctedName.substring(0, 150)
          : correctedName,
      billingPolicy: billingPolicy,
      proposedConfiguration: correctedConfig,
    );

    if (isClosed) {
      return createRes.suite;
    }

    if (createRes.failure != null) {
      emit(
        current.copyWith(
          isCreatingCorrectedDraft: false,
          actionError: createRes.failure!.message,
        ),
      );
      return null;
    }

    emit(
      current.copyWith(
        isCreatingCorrectedDraft: false,
        createdCorrectedSuite: createRes.suite,
      ),
    );
    return createRes.suite;
  }

  static BillingConfiguration applySuggestedChanges(
    BillingConfiguration base,
    List<SuggestedConfigChangeItem> changes,
  ) {
    var currency = base.currency;
    var recurringPriceMinor = base.recurringPriceMinor;
    var billingInterval = base.billingInterval;
    var trialDays = base.trialDays;
    var discountEnabled = base.discountEnabled;
    var discountPercent = base.discountPercent;
    var discountDurationMonths = base.discountDurationMonths;
    var taxEnabled = base.taxEnabled;
    var quantity = base.quantity;

    for (final change in changes) {
      final val = change.suggestedValue;
      switch (change.field) {
        case 'currency':
          if (val is String && val.toUpperCase() == 'USD') {
            currency = 'USD';
          }
        case 'recurring_price_minor':
          final parsed = val is num
              ? val.toInt()
              : int.tryParse(val.toString());
          if (parsed != null && parsed > 0) {
            recurringPriceMinor = parsed;
          }
        case 'billing_interval':
          if (val is String && val.toLowerCase() == 'month') {
            billingInterval = 'month';
          }
        case 'trial_days':
          final parsed = val is num
              ? val.toInt()
              : int.tryParse(val.toString());
          if (parsed != null && parsed >= 0 && parsed <= 365) {
            trialDays = parsed;
          }
        case 'discount_enabled':
          if (val is bool) {
            discountEnabled = val;
          } else if (val.toString().toLowerCase() == 'true') {
            discountEnabled = true;
          } else if (val.toString().toLowerCase() == 'false') {
            discountEnabled = false;
          }
        case 'discount_percent':
          final parsed = val is num
              ? val.toInt()
              : int.tryParse(val.toString());
          if (parsed != null && parsed >= 0 && parsed <= 100) {
            discountPercent = parsed;
          }
        case 'discount_duration_months':
          final parsed = val is num
              ? val.toInt()
              : int.tryParse(val.toString());
          if (parsed != null && (parsed == 0 || parsed == 1)) {
            discountDurationMonths = parsed;
          }
        case 'tax_enabled':
          if (val is bool && !val) {
            taxEnabled = false;
          }
        case 'quantity':
          final parsed = val is num
              ? val.toInt()
              : int.tryParse(val.toString());
          if (parsed == 1) {
            quantity = 1;
          }
      }
    }

    if (discountEnabled && discountDurationMonths == 0) {
      discountDurationMonths = 1;
    }
    if (!discountEnabled) {
      discountPercent = 0;
      discountDurationMonths = 0;
    }

    return BillingConfiguration(
      currency: currency,
      recurringPriceMinor: recurringPriceMinor,
      billingInterval: billingInterval,
      trialDays: trialDays,
      discountEnabled: discountEnabled,
      discountPercent: discountPercent,
      discountDurationMonths: discountDurationMonths,
      taxEnabled: taxEnabled,
      quantity: quantity,
    );
  }
}
