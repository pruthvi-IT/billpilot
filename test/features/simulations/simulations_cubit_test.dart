import 'package:billpilot/core/errors/failure.dart';
import 'package:billpilot/core/utils/formatters.dart';
import 'package:billpilot/features/projects/domain/entities/project.dart';
import 'package:billpilot/features/projects/domain/repositories/projects_repository.dart';
import 'package:billpilot/features/simulations/data/models/billing_rules_model.dart';
import 'package:billpilot/features/simulations/data/models/test_scenario_model.dart';
import 'package:billpilot/features/simulations/data/models/test_suite_model.dart';
import 'package:billpilot/features/simulations/domain/entities/billing_configuration.dart';
import 'package:billpilot/features/simulations/domain/entities/billing_rules.dart';
import 'package:billpilot/features/simulations/domain/entities/test_scenario.dart';
import 'package:billpilot/features/simulations/domain/entities/test_suite.dart';
import 'package:billpilot/features/simulations/domain/repositories/simulation_repository.dart';
import 'package:billpilot/features/simulations/presentation/cubit/simulations_cubit.dart';
import 'package:billpilot/features/simulations/presentation/cubit/simulations_state.dart';
import 'package:billpilot/features/simulations/presentation/cubit/test_suite_workflow_cubit.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockProjectsRepository extends Mock implements ProjectsRepository {}

class MockSimulationRepository extends Mock implements SimulationRepository {}

final _project1 = Project(
  id: 'proj-1',
  name: 'CloudDesk SaaS',
  description: 'Validation workspace',
  createdAt: DateTime.utc(2026, 12, 12, 8, 0),
  updatedAt: DateTime.utc(2026, 12, 12, 8, 0),
);

TestSuite _suite({
  String status = 'draft',
  BillingPolicyAnalysis? analysis,
  List<String> clarifications = const [],
  DateTime? approvedAt,
}) {
  return TestSuite(
    id: 'suite-1',
    projectId: 'proj-1',
    name: 'CloudDesk Subscription Lifecycle',
    billingPolicy:
        'Customers receive a 14-day free trial. The monthly subscription costs \$29.',
    proposedConfiguration: BillingConfiguration.cloudDeskDefault,
    extractedAnalysis: analysis,
    clarificationQuestions: clarifications,
    status: status,
    approvedAt: approvedAt,
    createdAt: DateTime.utc(2026, 12, 12, 8, 0),
    updatedAt: DateTime.utc(2026, 12, 12, 8, 5),
  );
}

const _completeAnalysis = BillingPolicyAnalysis(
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
);

final _sampleScenarios = [
  TestScenario(
    id: 'sc-1',
    testSuiteId: 'suite-1',
    name: 'Free Trial Verification',
    description: 'Trial generates zero invoice',
    scenarioType: 'free_trial',
    executionOrder: 1,
    parameters: const ScenarioParameters(
      trialDays: 14,
      advanceDays: 0,
      billingCycleIndex: 0,
    ),
    expectedAssertions: const ExpectedAssertions(
      assertionKey: 'free_trial_invoice_total',
      expectedAmountMinor: 0,
      currency: 'USD',
      descriptions: ['Invoice total must be 0 cents'],
      businessRationale: '14-day free trial',
    ),
    createdAt: DateTime.utc(2026, 12, 12, 8, 6),
  ),
];

void main() {
  late MockProjectsRepository projectsRepo;
  late MockSimulationRepository simRepo;

  setUpAll(() {
    registerFallbackValue(BillingConfiguration.cloudDeskDefault);
  });

  setUp(() {
    projectsRepo = MockProjectsRepository();
    simRepo = MockSimulationRepository();
  });

  test(
    'parseCurrencyToMinorUnits converts decimal USD without float error',
    () {
      expect(AppFormatters.parseCurrencyToMinorUnits('29'), 2900);
      expect(AppFormatters.parseCurrencyToMinorUnits('29.00'), 2900);
      expect(AppFormatters.parseCurrencyToMinorUnits('23.2'), 2320);
      expect(AppFormatters.parseCurrencyToMinorUnits(r'$19.99'), 1999);
      expect(AppFormatters.parseCurrencyToMinorUnits('abc'), isNull);
      expect(AppFormatters.parseCurrencyToMinorUnits('10.999'), isNull);
    },
  );

  test(
    'TestSuiteModel, PolicyAnalysisResultModel, TestScenarioModel parse JSON',
    () {
      final suiteJson = {
        'id': 'suite-1',
        'project_id': 'proj-1',
        'name': 'CloudDesk Subscription Lifecycle',
        'billing_policy': '14-day trial, \$29/month',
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
        'extracted_rules': {
          'analysis_status': 'complete',
          'rules': {
            'currency': 'USD',
            'recurring_price_minor': 2900,
            'billing_interval': 'month',
            'trial_days': 14,
            'first_paid_month_discount_percent': 20,
            'discount_duration_months': 1,
            'renewal_price_minor': 2900,
            'tax_enabled': false,
            'quantity': 1,
          },
          'assumptions': <String>[],
          'clarification_questions': <String>[],
          'unsupported_requirements': <String>[],
        },
        'clarification_questions': <String>[],
        'status': 'ready_for_review',
        'approved_at': null,
        'created_at': '2026-12-12T08:00:00Z',
        'updated_at': '2026-12-12T08:05:00Z',
      };

      final suite = TestSuiteModel.fromJson(suiteJson);
      expect(suite.extractedAnalysis?.rules.recurringPriceMinor, 2900);
      expect(suite.canGenerateScenarios, isTrue);

      final analysisResult = PolicyAnalysisResultModel.fromJson({
        'test_suite_id': 'suite-1',
        'test_suite_status': 'ready_for_review',
        'analysis': suiteJson['extracted_rules'],
      });
      expect(analysisResult.analysis.isComplete, isTrue);

      final scenario = TestScenarioModel.fromJson({
        'id': 'sc-1',
        'test_suite_id': 'suite-1',
        'name': 'Free Trial',
        'description': 'Zero charge',
        'scenario_type': 'free_trial',
        'execution_order': 1,
        'parameters': {
          'trial_days': 14,
          'advance_days': 0,
          'billing_cycle_index': 0,
          'preconditions': ['New customer'],
        },
        'expected_assertions': {
          'assertion_key': 'free_trial_invoice_total',
          'expected_amount_minor': 0,
          'currency': 'USD',
          'descriptions': ['Total is \$0.00'],
          'business_rationale': 'Trial period',
        },
        'created_at': '2026-12-12T08:06:00Z',
      });
      expect(scenario.expectedAssertions.expectedAmountMinor, 0);
    },
  );

  blocTest<SimulationsCubit, SimulationsState>(
    'SimulationsCubit loads suites across projects and filters by status/search',
    build: () {
      when(() => projectsRepo.listProjects(limit: 100, offset: 0)).thenAnswer(
        (_) async => (
          data: PaginatedProjects(
            items: [_project1],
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
            _suite(status: 'draft'),
            _suite(status: 'approved', approvedAt: DateTime.utc(2026, 12, 12)),
          ],
          total: 2,
          failure: null,
        ),
      );
      return SimulationsCubit(
        projectsRepository: projectsRepo,
        simulationRepository: simRepo,
      );
    },
    act: (cubit) async {
      await cubit.loadSimulations();
      cubit.setStatusFilter('approved');
    },
    verify: (cubit) {
      final state = cubit.state as SimulationsLoaded;
      expect(state.items.length, 2);
      expect(state.filteredItems.length, 1);
      expect(state.filteredItems.single.suite.status, 'approved');
    },
  );

  test(
    'TestSuiteWorkflowCubit runs save -> analyze -> generate -> approve',
    () async {
      when(() => projectsRepo.listProjects(limit: 100, offset: 0)).thenAnswer(
        (_) async => (
          data: PaginatedProjects(
            items: [_project1],
            total: 1,
            limit: 100,
            offset: 0,
          ),
          failure: null,
        ),
      );
      when(
        () => simRepo.createTestSuite(
          projectId: 'proj-1',
          name: 'CloudDesk Subscription Lifecycle',
          billingPolicy: '14-day free trial, \$29/mo',
          proposedConfiguration: any(named: 'proposedConfiguration'),
        ),
      ).thenAnswer(
        (_) async => (suite: _suite(status: 'draft'), failure: null),
      );
      when(() => simRepo.analyzeTestSuite('suite-1')).thenAnswer(
        (_) async => (
          result: const PolicyAnalysisResult(
            testSuiteId: 'suite-1',
            testSuiteStatus: 'ready_for_review',
            analysis: _completeAnalysis,
          ),
          failure: null,
        ),
      );
      when(() => simRepo.getTestSuite('suite-1')).thenAnswer(
        (_) async => (
          suite: _suite(
            status: 'ready_for_review',
            analysis: _completeAnalysis,
          ),
          failure: null,
        ),
      );
      when(
        () => simRepo.generateScenarios('suite-1'),
      ).thenAnswer((_) async => (scenarios: _sampleScenarios, failure: null));
      when(() => simRepo.approveTestSuite('suite-1')).thenAnswer(
        (_) async => (
          approval: TestSuiteApproval(
            id: 'suite-1',
            status: 'approved',
            approvedAt: DateTime.utc(2026, 12, 12, 8, 10),
            scenarioCount: 1,
          ),
          failure: null,
        ),
      );

      final cubit = TestSuiteWorkflowCubit(
        projectsRepository: projectsRepo,
        simulationRepository: simRepo,
      );

      await cubit.initializeNew(initialProjectId: 'proj-1');
      cubit.updateDraft(
        name: 'CloudDesk Subscription Lifecycle',
        billingPolicy: '14-day free trial, \$29/mo',
      );
      final saved = await cubit.saveDraft();
      expect(saved, isTrue);
      expect(cubit.state.suite?.id, 'suite-1');

      await cubit.analyzePolicy();
      expect(cubit.state.suite?.status, 'ready_for_review');
      expect(cubit.state.currentStep, 2);

      await cubit.generateScenarios();
      expect(cubit.state.scenarios.length, 1);
      expect(cubit.state.currentStep, 3);

      when(() => simRepo.getTestSuite('suite-1')).thenAnswer(
        (_) async => (
          suite: _suite(
            status: 'approved',
            analysis: _completeAnalysis,
            approvedAt: DateTime.utc(2026, 12, 12, 8, 10),
          ),
          failure: null,
        ),
      );
      await cubit.approveSuite();
      expect(cubit.state.isApproved, isTrue);

      await cubit.close();
    },
  );

  test('TestSuiteWorkflowCubit handles backend failure safely', () async {
    when(() => projectsRepo.listProjects(limit: 100, offset: 0)).thenAnswer(
      (_) async => (
        data: null,
        failure: const ServerFailure(message: 'Failed to load projects'),
      ),
    );

    final cubit = TestSuiteWorkflowCubit(
      projectsRepository: projectsRepo,
      simulationRepository: simRepo,
    );
    await cubit.initializeNew();
    expect(cubit.state.loadError, 'Failed to load projects');
    await cubit.close();
  });
}
