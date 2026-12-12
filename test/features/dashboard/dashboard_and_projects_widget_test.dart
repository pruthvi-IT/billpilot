import 'package:billpilot/core/di/injection.dart';
import 'package:billpilot/core/theme/app_theme.dart';
import 'package:billpilot/features/auth/domain/entities/auth_user.dart';
import 'package:billpilot/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:billpilot/features/auth/presentation/cubit/auth_state.dart';
import 'package:billpilot/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:billpilot/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:billpilot/features/dashboard/presentation/cubit/dashboard_cubit.dart';
import 'package:billpilot/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:billpilot/features/projects/domain/entities/project.dart';
import 'package:billpilot/features/projects/domain/repositories/projects_repository.dart';
import 'package:billpilot/features/projects/presentation/cubit/project_details_cubit.dart';
import 'package:billpilot/features/projects/presentation/cubit/project_form_cubit.dart';
import 'package:billpilot/features/projects/presentation/cubit/projects_cubit.dart';
import 'package:billpilot/features/projects/presentation/pages/project_details_page.dart';
import 'package:billpilot/features/projects/presentation/pages/projects_page.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthCubit extends MockCubit<AuthState> implements AuthCubit {}

class MockDashboardRepository extends Mock implements DashboardRepository {}

class MockProjectsRepository extends Mock implements ProjectsRepository {}

void main() {
  late MockAuthCubit authCubit;
  late MockDashboardRepository dashboardRepository;
  late MockProjectsRepository projectsRepository;

  final sampleProject = Project(
    id: 'proj-1',
    name: 'CloudDesk SaaS',
    description: 'Subscription billing validation',
    createdAt: DateTime.utc(2026, 12, 12, 8, 0),
    updatedAt: DateTime.utc(2026, 12, 12, 8, 5),
  );

  final sampleSummary = DashboardSummary(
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

  setUp(() async {
    await getIt.reset();
    authCubit = MockAuthCubit();
    dashboardRepository = MockDashboardRepository();
    projectsRepository = MockProjectsRepository();

    when(() => authCubit.state).thenReturn(
      const AuthAuthenticated(
        AuthUser(
          email: 'engineering@example.com',
          name: 'CloudDesk Engineering',
          workspace: 'CloudDesk',
          accountType: 'demo',
        ),
      ),
    );

    getIt.registerFactory<DashboardCubit>(
      () => DashboardCubit(dashboardRepository: dashboardRepository),
    );
    getIt.registerFactory<ProjectsCubit>(
      () => ProjectsCubit(projectsRepository: projectsRepository),
    );
    getIt.registerFactory<ProjectDetailsCubit>(
      () => ProjectDetailsCubit(projectsRepository: projectsRepository),
    );
    getIt.registerFactory<ProjectFormCubit>(
      () => ProjectFormCubit(projectsRepository: projectsRepository),
    );
  });

  tearDown(() async {
    await getIt.reset();
  });

  Widget wrapWithApp(Widget child, {Size size = const Size(1440, 900)}) {
    return MediaQuery(
      data: MediaQueryData(size: size),
      child: MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider<AuthCubit>.value(
          value: authCubit,
          child: Scaffold(body: child),
        ),
      ),
    );
  }

  testWidgets('DashboardPage renders live metrics on desktop and mobile', (
    tester,
  ) async {
    when(
      () => dashboardRepository.getDashboardSummary(),
    ).thenAnswer((_) async => (summary: sampleSummary, failure: null));

    await tester.binding.setSurfaceSize(const Size(1440, 900));
    await tester.pumpWidget(wrapWithApp(const DashboardPage()));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back, CloudDesk Engineering'), findsOneWidget);
    expect(find.text('Total Projects'), findsOneWidget);
    expect(find.text('Detected Overbilling'), findsOneWidget);
    expect(find.text(r'$5.80'), findsWidgets);
    expect(find.text('CloudDesk Subscription Lifecycle'), findsOneWidget);
    expect(find.text('Discrepancy Detected'), findsOneWidget);

    await tester.binding.setSurfaceSize(const Size(430, 900));
    await tester.pumpWidget(
      wrapWithApp(const DashboardPage(), size: const Size(430, 900)),
    );
    await tester.pumpAndSettle();
    expect(find.text('CloudDesk Subscription Lifecycle'), findsOneWidget);
  });

  testWidgets('ProjectsPage renders list and opens New Project dialog', (
    tester,
  ) async {
    when(
      () => projectsRepository.listProjects(limit: 20, offset: 0),
    ).thenAnswer(
      (_) async => (
        data: PaginatedProjects(
          items: [sampleProject],
          total: 1,
          limit: 20,
          offset: 0,
        ),
        failure: null,
      ),
    );

    await tester.binding.setSurfaceSize(const Size(1440, 900));
    await tester.pumpWidget(wrapWithApp(const ProjectsPage()));
    await tester.pumpAndSettle();

    expect(find.text('CloudDesk SaaS'), findsOneWidget);
    expect(find.text('Showing 1–1 of 1 projects'), findsOneWidget);

    await tester.tap(find.text('New Project'));
    await tester.pumpAndSettle();

    expect(find.text('Create Project'), findsWidgets);
    expect(find.text('Description (Optional)'), findsOneWidget);
  });

  testWidgets('ProjectDetailsPage renders metadata and test suites', (
    tester,
  ) async {
    when(
      () => projectsRepository.getProject('proj-1'),
    ).thenAnswer((_) async => (project: sampleProject, failure: null));
    when(
      () => projectsRepository.listProjectTestSuites(
        'proj-1',
        limit: 50,
        offset: 0,
      ),
    ).thenAnswer(
      (_) async => (
        data: PaginatedTestSuites(
          items: [
            ProjectTestSuite(
              id: 'suite-1',
              projectId: 'proj-1',
              name: 'CloudDesk Subscription Lifecycle',
              status: 'approved',
              approvedAt: DateTime.utc(2026, 12, 12, 8, 10),
              createdAt: DateTime.utc(2026, 12, 12, 8, 1),
              updatedAt: DateTime.utc(2026, 12, 12, 8, 10),
            ),
          ],
          total: 1,
          limit: 50,
          offset: 0,
        ),
        failure: null,
      ),
    );

    await tester.binding.setSurfaceSize(const Size(1440, 900));
    await tester.pumpWidget(
      wrapWithApp(const ProjectDetailsPage(projectId: 'proj-1')),
    );
    await tester.pumpAndSettle();

    expect(find.text('CloudDesk SaaS'), findsOneWidget);
    expect(find.text('CloudDesk Subscription Lifecycle'), findsOneWidget);
    expect(find.text('Approved'), findsOneWidget);
    expect(find.text('New Test Suite'), findsOneWidget);
  });
}
