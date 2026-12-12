import 'package:billpilot/core/errors/failure.dart';
import 'package:billpilot/features/dashboard/data/models/dashboard_summary_model.dart';
import 'package:billpilot/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:billpilot/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:billpilot/features/dashboard/presentation/cubit/dashboard_cubit.dart';
import 'package:billpilot/features/dashboard/presentation/cubit/dashboard_state.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockDashboardRepository extends Mock implements DashboardRepository {}

DashboardSummary _sampleSummary({bool empty = false}) {
  if (empty) {
    return const DashboardSummary(
      totalProjects: 0,
      completedTestSuites: 0,
      passedFinancialChecks: 0,
      failedFinancialChecks: 0,
      inconclusiveAssertions: 0,
      totalEvaluatedAssertions: 0,
      inconclusiveExecutions: 0,
      detectedOverbillingMinor: 0,
      detectedUnderbillingMinor: 0,
      currency: 'USD',
      recentSimulations: [],
      billing: DashboardBillingOverview(
        reportedBillableSuites: 0,
        unitPriceMinor: 200,
        currency: 'USD',
        estimatedUpcomingChargesMinor: 0,
      ),
    );
  }

  return DashboardSummary(
    totalProjects: 1,
    completedTestSuites: 1,
    passedFinancialChecks: 2,
    failedFinancialChecks: 1,
    inconclusiveAssertions: 0,
    totalEvaluatedAssertions: 3,
    inconclusiveExecutions: 0,
    detectedOverbillingMinor: 580,
    detectedUnderbillingMinor: 0,
    currency: 'USD',
    recentSimulations: [
      RecentSimulation(
        executionId: 'exec-1',
        testSuiteId: 'suite-1',
        testSuiteName: 'CloudDesk Subscription Lifecycle',
        projectId: 'proj-1',
        projectName: 'CloudDesk SaaS',
        executionStatus: 'completed',
        financialOutcome: 'failed',
        passedChecks: 2,
        failedChecks: 1,
        inconclusiveChecks: 0,
        createdAt: DateTime.utc(2026, 12, 12, 8, 0),
        durationSeconds: 32,
      ),
    ],
    billing: const DashboardBillingOverview(
      reportedBillableSuites: 1,
      unitPriceMinor: 200,
      currency: 'USD',
      estimatedUpcomingChargesMinor: 200,
      latestInvoiceStatus: 'paid',
      latestInvoiceAmountDueMinor: 200,
      latestInvoiceAmountPaidMinor: 200,
    ),
  );
}

void main() {
  late MockDashboardRepository repository;

  setUp(() {
    repository = MockDashboardRepository();
  });

  test('DashboardSummaryModel.fromJson parses integer minor units', () {
    final model = DashboardSummaryModel.fromJson({
      'total_projects': 1,
      'completed_test_suites': 1,
      'passed_financial_checks': 2,
      'failed_financial_checks': 1,
      'inconclusive_assertions': 0,
      'total_evaluated_assertions': 3,
      'inconclusive_executions': 0,
      'detected_overbilling_minor': 580,
      'detected_underbilling_minor': 0,
      'currency': 'USD',
      'recent_simulations': [
        {
          'execution_id': 'exec-1',
          'test_suite_id': 'suite-1',
          'test_suite_name': 'CloudDesk Lifecycle',
          'project_id': 'proj-1',
          'project_name': 'CloudDesk SaaS',
          'execution_status': 'completed',
          'financial_outcome': 'failed',
          'passed_checks': 2,
          'failed_checks': 1,
          'inconclusive_checks': 0,
          'created_at': '2026-12-12T08:00:00Z',
          'duration_seconds': 32,
        },
      ],
      'billing': {
        'reported_billable_suites': 1,
        'unit_price_minor': 200,
        'currency': 'USD',
        'estimated_upcoming_charges_minor': 200,
        'latest_invoice_status': 'paid',
        'latest_invoice_amount_due_minor': 200,
        'latest_invoice_amount_paid_minor': 200,
      },
    });

    expect(model.detectedOverbillingMinor, 580);
    expect(model.billing.unitPriceMinor, 200);
    expect(model.recentSimulations.single.financialOutcome, 'failed');
  });

  blocTest<DashboardCubit, DashboardState>(
    'emits Loading then Loaded when summary succeeds',
    build: () {
      when(
        () => repository.getDashboardSummary(),
      ).thenAnswer((_) async => (summary: _sampleSummary(), failure: null));
      return DashboardCubit(dashboardRepository: repository);
    },
    act: (cubit) => cubit.loadDashboard(),
    expect: () => [
      const DashboardLoading(),
      DashboardLoaded(summary: _sampleSummary()),
    ],
  );

  blocTest<DashboardCubit, DashboardState>(
    'emits Loading then Empty when summary is empty',
    build: () {
      when(() => repository.getDashboardSummary()).thenAnswer(
        (_) async => (summary: _sampleSummary(empty: true), failure: null),
      );
      return DashboardCubit(dashboardRepository: repository);
    },
    act: (cubit) => cubit.loadDashboard(),
    expect: () => [
      const DashboardLoading(),
      DashboardEmpty(summary: _sampleSummary(empty: true)),
    ],
  );

  blocTest<DashboardCubit, DashboardState>(
    'preserves previous summary and attaches error message on refresh failure',
    build: () {
      var calls = 0;
      when(() => repository.getDashboardSummary()).thenAnswer((_) async {
        calls++;
        if (calls == 1) {
          return (summary: _sampleSummary(), failure: null);
        }
        return (
          summary: null,
          failure: const ServerFailure(
            message: 'Backend temporarily unavailable',
          ),
        );
      });
      return DashboardCubit(dashboardRepository: repository);
    },
    act: (cubit) async {
      await cubit.loadDashboard();
      await cubit.refresh();
    },
    expect: () => [
      const DashboardLoading(),
      DashboardLoaded(summary: _sampleSummary()),
      DashboardRefreshing(previousSummary: _sampleSummary()),
      DashboardLoaded(
        summary: _sampleSummary(),
        refreshErrorMessage: 'Backend temporarily unavailable',
      ),
    ],
  );
}
