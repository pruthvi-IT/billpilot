import 'package:equatable/equatable.dart';

import '../../../projects/domain/entities/project.dart';
import '../../domain/entities/billing_configuration.dart';
import '../../domain/entities/test_scenario.dart';
import '../../domain/entities/test_suite.dart';

class TestSuiteWorkflowState extends Equatable {
  const TestSuiteWorkflowState({
    this.isInitializing = false,
    this.isSaving = false,
    this.isAnalyzing = false,
    this.isGeneratingScenarios = false,
    this.isApproving = false,
    this.currentStep = 0,
    this.projects = const [],
    this.selectedProjectId,
    this.name = '',
    this.billingPolicy = '',
    this.proposedConfiguration = BillingConfiguration.cloudDeskDefault,
    this.hasUnsavedChanges = false,
    this.suite,
    this.scenarios = const [],
    this.loadError,
    this.actionError,
    this.infoMessage,
  });

  final bool isInitializing;
  final bool isSaving;
  final bool isAnalyzing;
  final bool isGeneratingScenarios;
  final bool isApproving;
  final int currentStep;
  final List<Project> projects;
  final String? selectedProjectId;
  final String name;
  final String billingPolicy;
  final BillingConfiguration proposedConfiguration;
  final bool hasUnsavedChanges;
  final TestSuite? suite;
  final List<TestScenario> scenarios;
  final String? loadError;
  final String? actionError;
  final String? infoMessage;

  bool get isBusy =>
      isInitializing ||
      isSaving ||
      isAnalyzing ||
      isGeneratingScenarios ||
      isApproving;

  bool get isApproved => suite?.isApproved ?? false;
  bool get isEditable => suite == null || suite!.isEditable;

  TestSuiteWorkflowState copyWith({
    bool? isInitializing,
    bool? isSaving,
    bool? isAnalyzing,
    bool? isGeneratingScenarios,
    bool? isApproving,
    int? currentStep,
    List<Project>? projects,
    String? selectedProjectId,
    bool clearSelectedProject = false,
    String? name,
    String? billingPolicy,
    BillingConfiguration? proposedConfiguration,
    bool? hasUnsavedChanges,
    TestSuite? suite,
    List<TestScenario>? scenarios,
    String? loadError,
    bool clearLoadError = false,
    String? actionError,
    bool clearActionError = false,
    String? infoMessage,
    bool clearInfoMessage = false,
  }) {
    return TestSuiteWorkflowState(
      isInitializing: isInitializing ?? this.isInitializing,
      isSaving: isSaving ?? this.isSaving,
      isAnalyzing: isAnalyzing ?? this.isAnalyzing,
      isGeneratingScenarios:
          isGeneratingScenarios ?? this.isGeneratingScenarios,
      isApproving: isApproving ?? this.isApproving,
      currentStep: currentStep ?? this.currentStep,
      projects: projects ?? this.projects,
      selectedProjectId: clearSelectedProject
          ? null
          : (selectedProjectId ?? this.selectedProjectId),
      name: name ?? this.name,
      billingPolicy: billingPolicy ?? this.billingPolicy,
      proposedConfiguration:
          proposedConfiguration ?? this.proposedConfiguration,
      hasUnsavedChanges: hasUnsavedChanges ?? this.hasUnsavedChanges,
      suite: suite ?? this.suite,
      scenarios: scenarios ?? this.scenarios,
      loadError: clearLoadError ? null : (loadError ?? this.loadError),
      actionError: clearActionError ? null : (actionError ?? this.actionError),
      infoMessage: clearInfoMessage ? null : (infoMessage ?? this.infoMessage),
    );
  }

  @override
  List<Object?> get props => [
    isInitializing,
    isSaving,
    isAnalyzing,
    isGeneratingScenarios,
    isApproving,
    currentStep,
    projects,
    selectedProjectId,
    name,
    billingPolicy,
    proposedConfiguration,
    hasUnsavedChanges,
    suite,
    scenarios,
    loadError,
    actionError,
    infoMessage,
  ];
}
