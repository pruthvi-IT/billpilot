abstract final class RouteNames {
  static const String login = '/login';
  static const String dashboard = '/dashboard';
  static const String projects = '/projects';
  static const String projectDetailsPattern = '/projects/:projectId';
  static const String simulations = '/simulations';
  static const String newSimulation = '/simulations/new';
  static const String simulationDetailsPattern = '/simulations/:suiteId';
  static const String suiteExecutionsPattern =
      '/test-suites/:suiteId/executions';
  static const String executionDetailsPattern = '/executions/:executionId';
  static const String executionReportPattern =
      '/executions/:executionId/report';
  static const String reports = '/reports';
  static const String billing = '/billing';
  static const String billingInvoiceDetailsPattern =
      '/billing/invoices/:invoiceId';

  static String projectDetails(String projectId) => '/projects/$projectId';
  static String newSimulationForProject(String projectId) =>
      '/simulations/new?projectId=$projectId';
  static String simulationDetails(String suiteId) => '/simulations/$suiteId';
  static String suiteExecutions(String suiteId) =>
      '/test-suites/$suiteId/executions';
  static String executionDetails(String executionId) =>
      '/executions/$executionId';
  static String executionReport(String executionId) =>
      '/executions/$executionId/report';
  static String billingInvoiceDetails(String stripeInvoiceId) =>
      '/billing/invoices/$stripeInvoiceId';
}
