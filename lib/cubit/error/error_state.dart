part of 'error_cubit.dart';

@immutable
sealed class ErrorState {}

final class ErrorInitial extends ErrorState {}

class ErrorLoading extends ErrorState {}

abstract class ErrorHasReport extends ErrorState {
  ErrorHasReport({required this.docId, required this.delivery});

  final String docId;
  final DeliveryState delivery;
}

class ErrorLoaded extends ErrorHasReport {
  ErrorLoaded({required super.docId, super.delivery = DeliveryState.saved});
}

class ErrorFeedbackFailure extends ErrorLoaded {
  ErrorFeedbackFailure({required super.docId, super.delivery});
}

class ErrorSubmitting extends ErrorHasReport {
  ErrorSubmitting({required super.docId, required super.delivery});
}

class ErrorSubmitted extends ErrorHasReport {
  ErrorSubmitted({required super.docId, required super.delivery});
}

class ErrorFailure extends ErrorState {
  final String message;

  ErrorFailure({required this.message});
}

class ErrorReportingDisabled extends ErrorState {}
