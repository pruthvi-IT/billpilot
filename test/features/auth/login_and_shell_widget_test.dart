import 'package:billpilot/app/router/app_router.dart';
import 'package:billpilot/core/di/injection.dart';
import 'package:billpilot/core/theme/app_theme.dart';
import 'package:billpilot/core/utils/external_url_launcher.dart';
import 'package:billpilot/features/auth/domain/entities/auth_user.dart';
import 'package:billpilot/features/auth/domain/repositories/auth_repository.dart';
import 'package:billpilot/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:billpilot/features/auth/presentation/cubit/auth_state.dart';
import 'package:billpilot/features/billing/domain/entities/billing_entities.dart';
import 'package:billpilot/features/billing/domain/repositories/billing_repository.dart';
import 'package:billpilot/features/billing/presentation/cubit/billing_cubit.dart';
import 'package:billpilot/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:billpilot/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:billpilot/features/dashboard/presentation/cubit/dashboard_cubit.dart';
import 'package:billpilot/features/projects/domain/entities/project.dart';
import 'package:billpilot/features/projects/domain/repositories/projects_repository.dart';
import 'package:billpilot/features/projects/presentation/cubit/projects_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockDashboardRepository extends Mock implements DashboardRepository {}

class MockProjectsRepository extends Mock implements ProjectsRepository {}

class MockBillingRepository extends Mock implements BillingRepository {}

void main() {
  setUp(() async {
    await getIt.reset();
    final dashboardRepo = MockDashboardRepository();
    final projectsRepo = MockProjectsRepository();
    final billingRepo = MockBillingRepository();
    when(() => dashboardRepo.getDashboardSummary()).thenAnswer(
      (_) async => (
        summary: const DashboardSummary(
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
        ),
        failure: null,
      ),
    );
    when(() => projectsRepo.listProjects(limit: 20, offset: 0)).thenAnswer(
      (_) async => (
        data: const PaginatedProjects(
          items: [],
          total: 0,
          limit: 20,
          offset: 0,
        ),
        failure: null,
      ),
    );
    getIt.registerFactory<DashboardCubit>(
      () => DashboardCubit(dashboardRepository: dashboardRepo),
    );
    getIt.registerFactory<ProjectsCubit>(
      () => ProjectsCubit(projectsRepository: projectsRepo),
    );
    when(() => billingRepo.validateConfiguration()).thenAnswer(
      (_) async => (
        config: const BillingConfigInfo(
          valid: true,
          livemode: false,
          usageReportingEnabled: true,
          meterEventName: 'billingcrash_completed_test_suites',
          unitPriceMinor: 200,
          currency: 'USD',
        ),
        failure: null,
      ),
    );
    when(() => billingRepo.listUsageEvents(limit: 50, offset: 0)).thenAnswer(
      (_) async => (
        summary: const UsageSummaryInfo(
          totalEvents: 0,
          reportedCount: 0,
          pendingCount: 0,
          failedCount: 0,
          totalReportedAmountMinor: 0,
          currency: 'USD',
          items: [],
        ),
        failure: null,
      ),
    );
    when(
      () => billingRepo.getInvoicePreview(),
    ).thenAnswer((_) async => (preview: null, failure: null));
    when(() => billingRepo.listInvoices(syncFromStripe: true)).thenAnswer(
      (_) async => (
        invoices: const BillingInvoiceListInfo(
          total: 0,
          paidCount: 0,
          openCount: 0,
          totalPaidMinor: 0,
          currency: 'USD',
          items: [],
        ),
        failure: null,
      ),
    );
    getIt.registerLazySingleton<ExternalUrlLauncher>(
      () => const BrowserExternalUrlLauncher(),
    );
    getIt.registerFactory<BillingCubit>(
      () => BillingCubit(billingRepository: billingRepo),
    );
  });

  tearDown(() async {
    await getIt.reset();
  });
  const demoUser = AuthUser(
    email: 'engineering@clouddesk.dev',
    name: 'CloudDesk Engineering',
    workspace: 'CloudDesk',
    accountType: 'demo',
  );

  Widget buildRoutedApp(
    AuthCubit authCubit, {
    Size size = const Size(1440, 900),
  }) {
    final appRouter = AppRouter.create(authCubit: authCubit);
    return MediaQuery(
      data: MediaQueryData(size: size),
      child: BlocProvider<AuthCubit>.value(
        value: authCubit,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: appRouter.router,
        ),
      ),
    );
  }

  testWidgets(
    'unauthenticated user is redirected to login and form validates input',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final repo = MockAuthRepository();
      when(() => repo.hasActiveSession).thenReturn(false);
      final cubit = AuthCubit(authRepository: repo)
        ..emit(const AuthUnauthenticated());

      await tester.pumpWidget(buildRoutedApp(cubit));
      await tester.pumpAndSettle();

      expect(find.text('Welcome back'), findsOneWidget);
      expect(
        find.text("Test tomorrow's billing.\nProtect today's revenue."),
        findsOneWidget,
      );

      // Submit empty form -> validation messages shown, repository not called.
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
      await tester.pump();
      expect(find.text('Email is required.'), findsOneWidget);
      expect(find.text('Password is required.'), findsOneWidget);
      verifyNever(
        () => repo.login(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      );
      await cubit.close();
    },
  );

  testWidgets(
    'authenticated desktop shell renders expanded sidebar and navigates routes',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final repo = MockAuthRepository();
      final cubit = AuthCubit(authRepository: repo)
        ..emit(const AuthAuthenticated(demoUser));

      await tester.pumpWidget(buildRoutedApp(cubit));
      await tester.pumpAndSettle();

      expect(find.text('Overview'), findsWidgets);
      expect(find.text('Projects'), findsOneWidget);
      expect(find.text('Simulations'), findsOneWidget);
      expect(find.text('Reports'), findsOneWidget);
      expect(find.text('Billing'), findsOneWidget);

      await tester.tap(find.text('Projects'));
      await tester.pumpAndSettle();
      expect(find.text('New Project'), findsOneWidget);

      await tester.tap(find.text('Billing'));
      await tester.pumpAndSettle();
      expect(find.text('Usage & Billing'), findsOneWidget);

      await cubit.close();
    },
  );

  testWidgets('tablet layout collapses sidebar into drawer menu', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final repo = MockAuthRepository();
    final cubit = AuthCubit(authRepository: repo)
      ..emit(const AuthAuthenticated(demoUser));

    await tester.pumpWidget(buildRoutedApp(cubit, size: const Size(800, 900)));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.menu_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Projects'), findsOneWidget);

    await cubit.close();
  });
}
