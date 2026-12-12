import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/cubit/auth_cubit.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/billing/presentation/pages/billing_page.dart';
import '../../features/billing/presentation/pages/invoice_details_page.dart';
import '../../features/dashboard/presentation/pages/dashboard_page.dart';
import '../../features/projects/presentation/pages/project_details_page.dart';
import '../../features/projects/presentation/pages/projects_page.dart';
import '../../features/reports/presentation/pages/financial_report_page.dart';
import '../../features/reports/presentation/pages/reports_page.dart';
import '../../features/simulations/presentation/pages/create_test_suite_page.dart';
import '../../features/simulations/presentation/pages/execution_history_page.dart';
import '../../features/simulations/presentation/pages/execution_progress_page.dart';
import '../../features/simulations/presentation/pages/review_test_suite_page.dart';
import '../../features/simulations/presentation/pages/simulations_page.dart';
import '../../shared/layouts/app_shell.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/state_views.dart';
import 'route_names.dart';

class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    _subscription = stream.asBroadcastStream().listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

class AppRouter {
  AppRouter._internal({
    required AuthCubit authCubit,
    required GoRouterRefreshStream refreshStream,
  }) : _refreshStream = refreshStream,
       router = GoRouter(
         initialLocation: RouteNames.dashboard,
         refreshListenable: refreshStream,
         redirect: (context, state) {
           final isAuthenticated = authCubit.state.isAuthenticated;
           final isLoginRoute = state.matchedLocation == RouteNames.login;

           if (!isAuthenticated && !isLoginRoute) {
             return RouteNames.login;
           }
           if (isAuthenticated && isLoginRoute) {
             return RouteNames.dashboard;
           }
           return null;
         },
         routes: [
           GoRoute(
             path: RouteNames.login,
             builder: (context, state) => const LoginPage(),
           ),
           ShellRoute(
             builder: (context, state, child) =>
                 AppShell(currentRoute: state.matchedLocation, child: child),
             routes: [
               GoRoute(
                 path: RouteNames.dashboard,
                 builder: (context, state) => const DashboardPage(),
               ),
               GoRoute(
                 path: RouteNames.projects,
                 builder: (context, state) => const ProjectsPage(),
               ),
               GoRoute(
                 path: RouteNames.projectDetailsPattern,
                 builder: (context, state) => ProjectDetailsPage(
                   projectId: state.pathParameters['projectId']!,
                 ),
               ),
               GoRoute(
                 path: RouteNames.simulations,
                 builder: (context, state) => const SimulationsPage(),
               ),
               GoRoute(
                 path: RouteNames.newSimulation,
                 builder: (context, state) => CreateTestSuitePage(
                   initialProjectId: state.uri.queryParameters['projectId'],
                 ),
               ),
               GoRoute(
                 path: RouteNames.simulationDetailsPattern,
                 builder: (context, state) => ReviewTestSuitePage(
                   suiteId: state.pathParameters['suiteId']!,
                 ),
               ),
               GoRoute(
                 path: RouteNames.suiteExecutionsPattern,
                 builder: (context, state) => ExecutionHistoryPage(
                   suiteId: state.pathParameters['suiteId']!,
                 ),
               ),
               GoRoute(
                 path: RouteNames.executionDetailsPattern,
                 builder: (context, state) => ExecutionProgressPage(
                   executionId: state.pathParameters['executionId']!,
                 ),
               ),
               GoRoute(
                 path: RouteNames.executionReportPattern,
                 builder: (context, state) => FinancialReportPage(
                   executionId: state.pathParameters['executionId']!,
                 ),
               ),
               GoRoute(
                 path: RouteNames.reports,
                 builder: (context, state) => const ReportsPage(),
               ),
               GoRoute(
                 path: RouteNames.billing,
                 builder: (context, state) => const BillingPage(),
               ),
               GoRoute(
                 path: RouteNames.billingInvoiceDetailsPattern,
                 builder: (context, state) => InvoiceDetailsPage(
                   stripeInvoiceId: state.pathParameters['invoiceId']!,
                 ),
               ),
             ],
           ),
         ],
         errorBuilder: (context, state) => Scaffold(
           body: AppEmptyState(
             icon: Icons.explore_off_outlined,
             title: 'Page not found',
             description:
                 'The requested route (${state.uri.path}) does not exist.',
             action: AppPrimaryButton(
               label: 'Go to Overview',
               onPressed: () => context.go(RouteNames.dashboard),
             ),
           ),
         ),
       );

  factory AppRouter.create({required AuthCubit authCubit}) {
    return AppRouter._internal(
      authCubit: authCubit,
      refreshStream: GoRouterRefreshStream(authCubit.stream),
    );
  }

  final GoRouterRefreshStream _refreshStream;
  final GoRouter router;

  void dispose() {
    _refreshStream.dispose();
  }
}
