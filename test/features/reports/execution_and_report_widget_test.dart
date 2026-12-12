import 'package:billpilot/core/di/injection.dart';
import 'package:billpilot/core/theme/app_theme.dart';
import 'package:billpilot/features/projects/domain/entities/project.dart';
import 'package:billpilot/features/projects/domain/repositories/projects_repository.dart';
import 'package:billpilot/features/reports/domain/entities/financial_report.dart';
import 'package:billpilot/features/reports/domain/repositories/reports_repository.dart';
import 'package:billpilot/features/reports/presentation/cubit/financial_report_cubit.dart';
import 'package:billpilot/features/reports/presentation/cubit/reports_cubit.dart';
import 'package:billpilot/features/reports/presentation/cubit/root_cause_analysis_cubit.dart';
import 'package:billpilot/features/reports/presentation/pages/financial_report_page.dart';
import 'package:billpilot/features/reports/presentation/pages/reports_page.dart';
import 'package:billpilot/features/simulations/domain/entities/billing_configuration.dart';
import 'package:billpilot/features/simulations/domain/entities/execution.dart';
import 'package:billpilot/features/simulations/domain/entities/test_suite.dart';
import 'package:billpilot/features/simulations/domain/repositories/execution_repository.dart';
import 'package:billpilot/features/simulations/domain/repositories/simulation_repository.dart';
import 'package:billpilot/features/simulations/presentation/cubit/execution_cubit.dart';
import 'package:billpilot/features/simulations/presentation/pages/execution_progress_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockExecutionRepository extends Mock implements ExecutionRepository {}

class MockSimulationRepository extends Mock implements SimulationRepository {}

class MockReportsRepository extends Mock implements ReportsRepository {}

class MockProjectsRepository extends Mock implements ProjectsRepository {}

void main() {
  late MockExecutionRepository execRepo;
  late MockSimulationRepository simRepo;
  late MockReportsRepository reportsRepo;
  late MockProjectsRepository projectsRepo;

  final completedExecution = TestExecution(
    id: 'exec-1',
    testSuiteId: 'suite-1',
    status: 'completed',
    inputSnapshot: const {
      'project_id': 'proj-1',
      'test_suite_name': 'CloudDesk Subscription Lifecycle',
      'scenarios': [1, 2, 3],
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
    stripeTestClockId: 'clock_123',
    stripeCustomerId: 'cus_123',
    stripeSubscriptionId: 'sub_123',
    startedAt: DateTime.utc(2026, 12, 12, 9, 0),
    completedAt: DateTime.utc(2026, 12, 12, 9, 5),
    createdAt: DateTime.utc(2026, 12, 12, 9, 0),
    updatedAt: DateTime.utc(2026, 12, 12, 9, 5),
  );

  final sampleAnalysis = BillingAnalysisItem(
    analysisId: 'an-1',
    executionId: 'exec-1',
    status: 'completed',
    analysisOutcome: 'complete',
    generatedAt: DateTime.utc(2026, 12, 12, 9, 6),
    modelName: 'gemini-3.1-flash-lite',
    promptVersion: 'v1',
    responseTimeMs: 900,
    findings: const [
      RootCauseFindingItem(
        findingId: 'f-1',
        relatedResultIds: ['res-2'],
        title: 'Missing first-paid-period promotional discount',
        verifiedDiscrepancy: 'First paid invoice exceeds expected by \$5.80.',
        inferredRootCause: 'Proposed configuration has discounts disabled.',
        confidenceLevel: 'high',
        confidenceReason: 'Configuration mismatch matches invoice evidence.',
        severity: 'high',
        affectedScenario: 'first_paid_invoice',
        evidenceReferences: ['in_first_paid'],
        recommendedActions: ['Enable 20% discount for first paid month.'],
        suggestedConfigurationChanges: [
          SuggestedConfigChangeItem(
            field: 'discount_enabled',
            currentValue: false,
            suggestedValue: true,
            reason: 'Enable promo discount',
          ),
        ],
        verificationSteps: ['Re-run simulation in Stripe sandbox.'],
        assumptions: [],
        clarificationQuestions: [],
      ),
    ],
  );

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
        scenarioId: 'sc-1',
        assertionKey: 'free_trial_invoice_total',
        expectedAmountMinor: 0,
        actualAmountMinor: 0,
        differenceAmountMinor: 0,
        currency: 'USD',
        status: 'pass',
        stripeInvoiceId: 'in_trial',
        evidence: const {'id': 'in_trial', 'total_minor': 0, 'status': 'paid'},
        createdAt: DateTime.utc(2026, 12, 12, 9, 5),
      ),
      VerificationResultItem(
        id: 'res-2',
        executionId: 'exec-1',
        scenarioId: 'sc-2',
        assertionKey: 'first_paid_invoice_total',
        expectedAmountMinor: 2320,
        actualAmountMinor: 2900,
        differenceAmountMinor: 580,
        currency: 'USD',
        status: 'fail',
        stripeInvoiceId: 'in_first_paid',
        evidence: const {
          'id': 'in_first_paid',
          'total_minor': 2900,
          'amount_due_minor': 2900,
          'amount_paid_minor': 2900,
          'status': 'paid',
          'currency': 'usd',
        },
        explanation: 'Actual exceeded expected by 580 cents.',
        createdAt: DateTime.utc(2026, 12, 12, 9, 5),
      ),
    ],
    analysisAvailable: true,
    latestAnalysis: sampleAnalysis,
    verifiedAt: DateTime.utc(2026, 12, 12, 9, 5),
  );

  setUp(() async {
    await getIt.reset();
    execRepo = MockExecutionRepository();
    simRepo = MockSimulationRepository();
    reportsRepo = MockReportsRepository();
    projectsRepo = MockProjectsRepository();

    getIt.registerFactory<ExecutionCubit>(
      () => ExecutionCubit(executionRepository: execRepo),
    );
    getIt.registerFactory<FinancialReportCubit>(
      () => FinancialReportCubit(
        reportsRepository: reportsRepo,
        executionRepository: execRepo,
        simulationRepository: simRepo,
      ),
    );
    getIt.registerFactory<RootCauseAnalysisCubit>(
      () => RootCauseAnalysisCubit(reportsRepository: reportsRepo),
    );
    getIt.registerFactory<ReportsCubit>(
      () => ReportsCubit(
        projectsRepository: projectsRepo,
        simulationRepository: simRepo,
        executionRepository: execRepo,
        reportsRepository: reportsRepo,
      ),
    );
  });

  tearDown(() async {
    await getIt.reset();
  });

  Widget wrap(Widget child) {
    return MediaQuery(
      data: const MediaQueryData(size: Size(1440, 900)),
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: child),
      ),
    );
  }

  testWidgets('ExecutionProgressPage renders Stripe resources and report CTA', (
    tester,
  ) async {
    when(
      () => execRepo.getExecution('exec-1'),
    ).thenAnswer((_) async => (execution: completedExecution, failure: null));
    when(() => execRepo.getExecutionUsage('exec-1')).thenAnswer(
      (_) async => (
        usage: const ExecutionUsageInfo(
          id: 'u-1',
          executionId: 'exec-1',
          status: 'reported',
          quantity: 1,
          unitPriceMinor: 200,
          currency: 'USD',
          stripeEventIdentifier: 'ev-1',
          meterEventName: 'billingcrash_completed_test_suites',
        ),
        failure: null,
      ),
    );

    await tester.binding.setSurfaceSize(const Size(1440, 900));
    await tester.pumpWidget(
      wrap(const ExecutionProgressPage(executionId: 'exec-1')),
    );
    await tester.pumpAndSettle();

    expect(find.text('CloudDesk Subscription Lifecycle'), findsOneWidget);
    expect(find.text('clock_123'), findsOneWidget);
    expect(find.text('View Financial Report'), findsOneWidget);
  });

  testWidgets(
    'FinancialReportPage renders summary, assertions, evidence, and AI recommendations',
    (tester) async {
      when(
        () => reportsRepo.getExecutionReport('exec-1'),
      ).thenAnswer((_) async => (report: sampleReport, failure: null));
      when(
        () => execRepo.getExecution('exec-1'),
      ).thenAnswer((_) async => (execution: completedExecution, failure: null));
      when(
        () => execRepo.getExecutionUsage('exec-1'),
      ).thenAnswer((_) async => (usage: null, failure: null));

      await tester.binding.setSurfaceSize(const Size(1440, 900));
      await tester.pumpWidget(
        wrap(const FinancialReportPage(executionId: 'exec-1')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sandbox Overbilling'), findsOneWidget);
      expect(find.text(r'$5.80'), findsWidgets);
      expect(find.text('first_paid_invoice_total'), findsOneWidget);
      expect(find.text('Copy Invoice ID'), findsOneWidget);
      expect(
        find.text('Missing first-paid-period promotional discount'),
        findsOneWidget,
      );
      expect(find.text('Prepare Corrected Test Suite'), findsOneWidget);
    },
  );

  testWidgets('ReportsPage renders completed report rows', (tester) async {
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
            name: 'CloudDesk Subscription Lifecycle',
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
          items: [completedExecution],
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

    await tester.binding.setSurfaceSize(const Size(1440, 900));
    await tester.pumpWidget(wrap(const ReportsPage()));
    await tester.pumpAndSettle();

    expect(find.text('Financial Validation Reports'), findsOneWidget);
    expect(find.text('CloudDesk Subscription Lifecycle'), findsOneWidget);
    expect(find.text('View Report'), findsOneWidget);
  });
}
