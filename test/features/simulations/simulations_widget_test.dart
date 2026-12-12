import 'package:billpilot/core/di/injection.dart';
import 'package:billpilot/core/theme/app_theme.dart';
import 'package:billpilot/features/projects/domain/entities/project.dart';
import 'package:billpilot/features/projects/domain/repositories/projects_repository.dart';
import 'package:billpilot/features/simulations/domain/entities/billing_configuration.dart';
import 'package:billpilot/features/simulations/domain/entities/billing_rules.dart';
import 'package:billpilot/features/simulations/domain/entities/test_scenario.dart';
import 'package:billpilot/features/simulations/domain/entities/test_suite.dart';
import 'package:billpilot/features/simulations/domain/repositories/simulation_repository.dart';
import 'package:billpilot/features/simulations/presentation/cubit/simulations_cubit.dart';
import 'package:billpilot/features/simulations/presentation/cubit/test_suite_workflow_cubit.dart';
import 'package:billpilot/features/simulations/presentation/pages/create_test_suite_page.dart';
import 'package:billpilot/features/simulations/presentation/pages/review_test_suite_page.dart';
import 'package:billpilot/features/simulations/presentation/pages/simulations_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockProjectsRepository extends Mock implements ProjectsRepository {}

class MockSimulationRepository extends Mock implements SimulationRepository {}

void main() {
  late MockProjectsRepository projectsRepo;
  late MockSimulationRepository simRepo;

  final project = Project(
    id: 'proj-1',
    name: 'CloudDesk SaaS',
    description: 'Validation workspace',
    createdAt: DateTime.utc(2026, 12, 12, 8, 0),
    updatedAt: DateTime.utc(2026, 12, 12, 8, 0),
  );

  final clarificationSuite = TestSuite(
    id: 'suite-clarify',
    projectId: 'proj-1',
    name: 'Ambiguous Policy Suite',
    billingPolicy: 'Monthly subscription with discount.',
    proposedConfiguration: BillingConfiguration.cloudDeskDefault,
    extractedAnalysis: const BillingPolicyAnalysis(
      analysisStatus: 'needs_clarification',
      rules: ExtractedBillingRules(currency: 'USD', billingInterval: 'month'),
      clarificationQuestions: ['What is the monthly subscription price?'],
    ),
    clarificationQuestions: const ['What is the monthly subscription price?'],
    status: 'needs_clarification',
    createdAt: DateTime.utc(2026, 12, 12, 8, 0),
    updatedAt: DateTime.utc(2026, 12, 12, 8, 5),
  );

  final approvedSuite = TestSuite(
    id: 'suite-approved',
    projectId: 'proj-1',
    name: 'CloudDesk Subscription Lifecycle',
    billingPolicy: '14-day free trial, \$29/month, 20% first-month discount.',
    proposedConfiguration: BillingConfiguration.cloudDeskDefault,
    extractedAnalysis: const BillingPolicyAnalysis(
      analysisStatus: 'complete',
      rules: ExtractedBillingRules(
        currency: 'USD',
        recurringPriceMinor: 2900,
        billingInterval: 'month',
        trialDays: 14,
        firstPaidMonthDiscountPercent: 20,
        discountDurationMonths: 1,
        renewalPriceMinor: 2900,
        taxEnabled: false,
        quantity: 1,
      ),
    ),
    status: 'approved',
    approvedAt: DateTime.utc(2026, 12, 12, 8, 15),
    createdAt: DateTime.utc(2026, 12, 12, 8, 0),
    updatedAt: DateTime.utc(2026, 12, 12, 8, 15),
  );

  final scenarios = [
    TestScenario(
      id: 'sc-1',
      testSuiteId: 'suite-approved',
      name: 'First Paid Invoice',
      description: 'Verifies 20% discount on first paid period',
      scenarioType: 'first_paid_invoice',
      executionOrder: 2,
      parameters: const ScenarioParameters(
        trialDays: 14,
        advanceDays: 14,
        billingCycleIndex: 1,
      ),
      expectedAssertions: const ExpectedAssertions(
        assertionKey: 'first_paid_invoice_total',
        expectedAmountMinor: 2320,
        currency: 'USD',
        descriptions: ['Expected total is \$23.20'],
        businessRationale: '20% off \$29.00',
      ),
      createdAt: DateTime.utc(2026, 12, 12, 8, 10),
    ),
  ];

  setUp(() async {
    await getIt.reset();
    projectsRepo = MockProjectsRepository();
    simRepo = MockSimulationRepository();

    when(() => projectsRepo.listProjects(limit: 100, offset: 0)).thenAnswer(
      (_) async => (
        data: PaginatedProjects(
          items: [project],
          total: 1,
          limit: 100,
          offset: 0,
        ),
        failure: null,
      ),
    );

    getIt.registerFactory<SimulationsCubit>(
      () => SimulationsCubit(
        projectsRepository: projectsRepo,
        simulationRepository: simRepo,
      ),
    );
    getIt.registerFactory<TestSuiteWorkflowCubit>(
      () => TestSuiteWorkflowCubit(
        projectsRepository: projectsRepo,
        simulationRepository: simRepo,
      ),
    );
  });

  tearDown(() async {
    await getIt.reset();
  });

  Widget wrap(Widget child, {Size size = const Size(1440, 900)}) {
    return MediaQuery(
      data: MediaQueryData(size: size),
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: child),
      ),
    );
  }

  testWidgets('SimulationsPage displays test suites and filters', (
    tester,
  ) async {
    when(
      () => simRepo.listProjectTestSuites('proj-1', limit: 100, offset: 0),
    ).thenAnswer(
      (_) async =>
          (items: [approvedSuite, clarificationSuite], total: 2, failure: null),
    );

    await tester.binding.setSurfaceSize(const Size(1440, 900));
    await tester.pumpWidget(wrap(const SimulationsPage()));
    await tester.pumpAndSettle();

    expect(find.text('Simulations & Test Suites'), findsOneWidget);
    expect(find.text('CloudDesk Subscription Lifecycle'), findsOneWidget);
    expect(find.text('Ambiguous Policy Suite'), findsOneWidget);
    expect(find.text('New Simulation'), findsOneWidget);
  });

  testWidgets('CreateTestSuitePage loads example policy in Stage 1', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    await tester.pumpWidget(
      wrap(const CreateTestSuitePage(initialProjectId: 'proj-1')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Stage 1 — Intended Billing Policy'), findsOneWidget);
    await tester.tap(find.text('Load Example'));
    await tester.pumpAndSettle();

    expect(find.text('CloudDesk Subscription Lifecycle'), findsOneWidget);
  });

  testWidgets('ReviewTestSuitePage displays clarification questions', (
    tester,
  ) async {
    when(
      () => simRepo.getTestSuite('suite-clarify'),
    ).thenAnswer((_) async => (suite: clarificationSuite, failure: null));
    when(() => simRepo.listScenarios('suite-clarify')).thenAnswer(
      (_) async => (scenarios: const <TestScenario>[], failure: null),
    );

    await tester.binding.setSurfaceSize(const Size(1440, 900));
    await tester.pumpWidget(
      wrap(const ReviewTestSuitePage(suiteId: 'suite-clarify')),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Clarification Needed Before Scenario Generation'),
      findsOneWidget,
    );
    expect(
      find.text('• What is the monthly subscription price?'),
      findsOneWidget,
    );
  });

  testWidgets(
    'ReviewTestSuitePage displays approved scenarios and lock banner',
    (tester) async {
      when(
        () => simRepo.getTestSuite('suite-approved'),
      ).thenAnswer((_) async => (suite: approvedSuite, failure: null));
      when(
        () => simRepo.listScenarios('suite-approved'),
      ).thenAnswer((_) async => (scenarios: scenarios, failure: null));

      await tester.binding.setSurfaceSize(const Size(1440, 900));
      await tester.pumpWidget(
        wrap(const ReviewTestSuitePage(suiteId: 'suite-approved')),
      );
      await tester.pumpAndSettle();

      expect(find.text('First Paid Invoice'), findsWidgets);
      expect(find.text(r'Expected: $23.20'), findsOneWidget);
      expect(find.textContaining('Approved on'), findsOneWidget);
    },
  );
}
