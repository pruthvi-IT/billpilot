import 'package:equatable/equatable.dart';

import '../../domain/entities/financial_report.dart';

class RootCauseAnalysisState extends Equatable {
  const RootCauseAnalysisState({
    this.analysis,
    this.isGenerating = false,
    this.errorMessage,
  });

  final BillingAnalysisItem? analysis;
  final bool isGenerating;
  final String? errorMessage;

  RootCauseAnalysisState copyWith({
    BillingAnalysisItem? analysis,
    bool? isGenerating,
    String? errorMessage,
    bool clearError = false,
  }) {
    return RootCauseAnalysisState(
      analysis: analysis ?? this.analysis,
      isGenerating: isGenerating ?? this.isGenerating,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [analysis, isGenerating, errorMessage];
}
