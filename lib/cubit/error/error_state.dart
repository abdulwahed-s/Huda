part of 'error_cubit.dart';

@immutable
sealed class ErrorState {}

final class ErrorInitial extends ErrorState {}

/// A forced retry is in flight (the person tapped retry).
class ErrorLoading extends ErrorState {}

/// Any state where an event exists for this error. [delivery] is where that
/// event is on its way to the server, so the status line never claims more
/// than is true (plan Phase 1 item 7).
abstract class ErrorHasReport extends ErrorState {
  ErrorHasReport({required this.docId, required this.delivery});

  /// The event id.
  final String docId;
  final DeliveryState delivery;
}

class ErrorLoaded extends ErrorHasReport {
  ErrorLoaded({required super.docId, super.delivery = DeliveryState.saved});
}

/// Sending the person's note failed; the report is still there, so the
/// note can be sent again.
class ErrorFeedbackFailure extends ErrorLoaded {
  ErrorFeedbackFailure({required super.docId, super.delivery});
}

class ErrorSubmitting extends ErrorHasReport {
  ErrorSubmitting({required super.docId, required super.delivery});
}

class ErrorSubmitted extends ErrorHasReport {
  ErrorSubmitted({required super.docId, required super.delivery});
}

/// No event could be created for this error.
class ErrorFailure extends ErrorState {
  final String message;

  ErrorFailure({required this.message});
}

class ErrorReportingDisabled extends ErrorState {}
