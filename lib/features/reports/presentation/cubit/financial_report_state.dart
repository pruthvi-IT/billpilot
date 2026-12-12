import 'package:equatable/equatable.dart';

import '../../../simulations/domain/entities/execution.dart';
import '../../../simulations/domain/entities/test_suite.dart';
import '../../domain/entities/financial_report.dart';

sealed class FinancialReportState extends Equatable {
  const FinancialReportState();

  @override
  List<Object?> get props => [];
}

final class FinancialReportInitial extends FinancialReportState {
  const FinancialReportInitial();
}

final class FinancialReportLoading extends FinancialReportState {
  const FinancialReportLoading();
}

final class FinancialReportLoaded extends FinancialReportState {
  const FinancialReportLoaded({
    required this.report,
    this.execution,
    this.usage,
    this.isCreatingCorrectedDraft = false,
    this.actionError,
    this.createdCorrectedSuite,
  });

  final ExecutionFinancialReport report;
  final TestExecution? execution;
  final ExecutionUsageInfo? usage;
  final bool isCreatingCorrectedDraft;
  final String? actionError;
  final TestSuite? createdCorrectedSuite;

  FinancialReportLoaded copyWith({
    ExecutionFinancialReport? report,
    TestExecution? execution,
    ExecutionUsageInfo? usage,
    bool? isCreatingCorrectedDraft,
    String? actionError,
    bool clearActionError = false,
    TestSuite? createdCorrectedSuite,
    bool clearCreatedSuite = false,
  }) {
    return FinancialReportLoaded(
      report: report ?? this.report,
      execution: execution ?? this.execution,
      usage: usage ?? this.usage,
      isCreatingCorrectedDraft:
          isCreatingCorrectedDraft ?? this.isCreatingCorrectedDraft,
      actionError: clearActionError ? null : (actionError ?? this.actionError),
      createdCorrectedSuite: clearCreatedSuite
          ? null
          : (createdCorrectedSuite ?? this.createdCorrectedSuite),
    );
  }

  @override
  List<Object?> get props => [
    report,
    execution,
    usage,
    isCreatingCorrectedDraft,
    actionError,
    createdCorrectedSuite,
  ];
}

final class FinancialReportError extends FinancialReportState {
  const FinancialReportError({required this.message});

  final String message;

  @override
  List<Object?> get props => [message];
}
