import 'package:billpilot/core/errors/failure.dart';
import 'package:billpilot/features/projects/domain/entities/project.dart';
import 'package:billpilot/features/projects/domain/repositories/projects_repository.dart';
import 'package:billpilot/features/reports/data/models/financial_report_model.dart';
import 'package:billpilot/features/reports/domain/entities/financial_report.dart';
import 'package:billpilot/features/reports/domain/repositories/reports_repository.dart';
import 'package:billpilot/features/reports/presentation/cubit/financial_report_cubit.dart';
import 'package:billpilot/features/reports/presentation/cubit/financial_report_state.dart';
import 'package:billpilot/features/reports/presentation/cubit/reports_cubit.dart';
import 'package:billpilot/features/reports/presentation/cubit/reports_state.dart';
import 'package:billpilot/features/reports/presentation/cubit/root_cause_analysis_cubit.dart';
import 'package:billpilot/features/simulations/domain/entities/billing_configuration.dart';
import 'package:billpilot/features/simulations/domain/entities/execution.dart';
import 'package:billpilot/features/simulations/domain/entities/test_suite.dart';
import 'package:billpilot/features/simulations/domain/repositories/execution_repository.dart';
import 'package:billpilot/features/simulations/domain/repositories/simulation_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockReportsRepository extends Mock implements ReportsRepository {}

class MockExecutionRepository extends Mock implements ExecutionRepository {}

class MockSimulationRepository extends Mock implements SimulationRepository {}

class MockProjectsRepository extends Mock implements ProjectsRepository {}

void main() {
  late MockReportsRepository reportsRepo;
  late MockExecutionRepository execRepo;
  late MockSimulationRepository simRepo;
  late MockProjectsRepository projectsRepo;

  setUpAll(() {
    registerFallbackValue(BillingConfiguration.cloudDeskDefault);
  });

  setUp(() {
    reportsRepo = MockReportsRepository();
    execRepo = MockExecutionRepository();
    simRepo = MockSimulationRepository();
    projectsRepo = MockProjectsRepository();
  });

  final sampleReport = ExecutionFinancialReport(
    executionId: 'exec-1',
    testSuiteName: 'CloudDesk Subscription Lifecycle',
    executionStatus: 'completed',
    financialOutcome: 'failed',
    totalAssertions: 3,
    passedAssertions: 2,
    failedAssertions: 1,
    errorAssertions: 0,
    skippedAssertions: 0,
    currency: 'USD',
    totalOverbillingMinor: 580,
    totalUnderbillingMinor: 0,
    results: [
      VerificationResultItem(
        id: 'res-1',
        executionId: 'exec-1',
        scenarioId: 'sc-2',
        assertionKey: 'first_paid_invoice_total',
        expectedAmountMinor: 2320,
        actualAmountMinor: 2900,
        differenceAmountMinor: 580,
        currency: 'USD',
        status: 'fail',
        stripeInvoiceId: 'in_123',
        evidence: const {'id': 'in_123', 'total_minor': 2900},
        explanation: 'Overbilling detected',
        createdAt: DateTime.utc(2026, 12, 12, 9, 5),
      ),
    ],
    verifiedAt: DateTime.utc(2026, 12, 12, 9, 5),
  );

  final sampleExecution = TestExecution(
    id: 'exec-1',
    testSuiteId: 'suite-1',
    status: 'completed',
    inputSnapshot: const {
      'project_id': 'proj-1',
      'test_suite_name': 'CloudDesk Subscription Lifecycle',
      'billing_policy': '14-day trial, \$29/month, 20% first-month discount.',
      'proposed_configuration': {
        'currency': 'USD',
        'recurring_price_minor': 2900,
        'billing_interval': 'month',
        'trial_days': 14,
        'discount_enabled': false,
        'discount_percent': 0,
        'discount_duration_months': 0,
        'tax_enabled': false,
        'quantity': 1,
      },
    },
    createdAt: DateTime.utc(2026, 12, 12, 9, 0),
    updatedAt: DateTime.utc(2026, 12, 12, 9, 5),
  );

  test('ExecutionFinancialReportModel.fromJson parses minor units', () {
    final model = ExecutionFinancialReportModel.fromJson({
      'execution_id': 'exec-1',
      'test_suite_name': 'CloudDesk Suite',
      'execution_status': 'completed',
      'financial_outcome': 'failed',
      'total_assertions': 3,
      'passed_assertions': 2,
      'failed_assertions': 1,
      'error_assertions': 0,
      'skipped_assertions': 0,
      'currency': 'USD',
      'total_overbilling_minor': 580,
      'total_underbilling_minor': 0,
      'results': [
        {
          'id': 'res-1',
          'execution_id': 'exec-1',
          'scenario_id': 'sc-2',
          'assertion_key': 'first_paid_invoice_total',
          'expected_amount_minor': 2320,
          'actual_amount_minor': 2900,
          'difference_amount_minor': 580,
          'currency': 'USD',
          'status': 'fail',
          'stripe_invoice_id': 'in_123',
          'created_at': '2026-12-12T09:05:00Z',
        },
      ],
    });
    expect(model.totalOverbillingMinor, 580);
    expect(model.results.single.differenceAmountMinor, 580);
  });

  test(
    'FinancialReportCubit applies suggested changes and creates corrected draft',
    () async {
      when(
        () => reportsRepo.getExecutionReport('exec-1'),
      ).thenAnswer((_) async => (report: sampleReport, failure: null));
      when(
        () => execRepo.getExecution('exec-1'),
      ).thenAnswer((_) async => (execution: sampleExecution, failure: null));
      when(
        () => execRepo.getExecutionUsage('exec-1'),
      ).thenAnswer((_) async => (usage: null, failure: null));

      final correctedSuite = TestSuite(
        id: 'suite-corrected',
        projectId: 'proj-1',
        name: 'CloudDesk Subscription Lifecycle (Corrected)',
        billingPolicy: '14-day trial, \$29/month, 20% first-month discount.',
        proposedConfiguration: const BillingConfiguration(
          recurringPriceMinor: 2900,
          trialDays: 14,
          discountEnabled: true,
          discountPercent: 20,
          discountDurationMonths: 1,
        ),
        status: 'draft',
        createdAt: DateTime.utc(2026, 12, 12, 9, 10),
        updatedAt: DateTime.utc(2026, 12, 12, 9, 10),
      );

      when(
        () => simRepo.createTestSuite(
          projectId: 'proj-1',
          name: 'CloudDesk Subscription Lifecycle (Corrected)',
          billingPolicy: '14-day trial, \$29/month, 20% first-month discount.',
          proposedConfiguration: any(named: 'proposedConfiguration'),
        ),
      ).thenAnswer((_) async => (suite: correctedSuite, failure: null));

      final cubit = FinancialReportCubit(
        reportsRepository: reportsRepo,
        executionRepository: execRepo,
        simulationRepository: simRepo,
      );

      await cubit.loadReport('exec-1');
      expect(cubit.state, isA<FinancialReportLoaded>());

      final updatedConfig = FinancialReportCubit.applySuggestedChanges(
        BillingConfiguration.cloudDeskDefault,
        const [
          SuggestedConfigChangeItem(
            field: 'discount_enabled',
            currentValue: false,
            suggestedValue: true,
            reason: 'Enable introductory discount',
          ),
          SuggestedConfigChangeItem(
            field: 'discount_percent',
            currentValue: 0,
            suggestedValue: 20,
            reason: '20% discount',
          ),
        ],
      );
      expect(updatedConfig.discountEnabled, isTrue);
      expect(updatedConfig.discountPercent, 20);
      expect(updatedConfig.discountDurationMonths, 1);

      final created = await cubit.createCorrectedDraft(
        correctedConfig: updatedConfig,
      );
      expect(created?.id, 'suite-corrected');
      await cubit.close();
    },
  );

  test('RootCauseAnalysisCubit handles Gemini failure safely', () async {
    when(() => reportsRepo.generateRootCauseAnalysis('exec-1')).thenAnswer(
      (_) async => (
        analysis: null,
        failure: const ServerFailure(message: 'Gemini quota exceeded'),
      ),
    );
    final cubit = RootCauseAnalysisCubit(reportsRepository: reportsRepo);
    await cubit.generateAnalysis('exec-1');
    expect(cubit.state.isGenerating, isFalse);
    expect(cubit.state.errorMessage, 'Gemini quota exceeded');
    await cubit.close();
  });

  test(
    'ReportsCubit loads completed execution reports across projects',
    () async {
      when(() => projectsRepo.listProjects(limit: 100, offset: 0)).thenAnswer(
        (_) async => (
          data: PaginatedProjects(
            items: [
              Project(
                id: 'proj-1',
                name: 'CloudDesk SaaS',
                createdAt: DateTime.utc(2026, 12, 12),
                updatedAt: DateTime.utc(2026, 12, 12),
              ),
            ],
            total: 1,
            limit: 100,
            offset: 0,
          ),
          failure: null,
        ),
      );
      when(
        () => simRepo.listProjectTestSuites('proj-1', limit: 100, offset: 0),
      ).thenAnswer(
        (_) async => (
          items: [
            TestSuite(
              id: 'suite-1',
              projectId: 'proj-1',
              name: 'CloudDesk Suite',
              billingPolicy: 'Policy',
              proposedConfiguration: BillingConfiguration.cloudDeskDefault,
              status: 'approved',
              createdAt: DateTime.utc(2026, 12, 12),
              updatedAt: DateTime.utc(2026, 12, 12),
            ),
          ],
          total: 1,
          failure: null,
        ),
      );
      when(
        () => execRepo.listSuiteExecutions('suite-1', limit: 50, offset: 0),
      ).thenAnswer(
        (_) async => (
          data: PaginatedExecutions(
            items: [sampleExecution],
            total: 1,
            limit: 50,
            offset: 0,
          ),
          failure: null,
        ),
      );
      when(
        () => reportsRepo.getExecutionReport('exec-1'),
      ).thenAnswer((_) async => (report: sampleReport, failure: null));

      final cubit = ReportsCubit(
        projectsRepository: projectsRepo,
        simulationRepository: simRepo,
        executionRepository: execRepo,
        reportsRepository: reportsRepo,
      );
      await cubit.loadReports();
      expect(cubit.state, isA<ReportsLoaded>());
      final loaded = cubit.state as ReportsLoaded;
      expect(loaded.items.length, 1);
      await cubit.close();
    },
  );
}
