import 'package:equatable/equatable.dart';

abstract class Failure extends Equatable {
  final String message;

  const Failure([this.message = 'Wystąpił nieznany błąd']);

  @override
  List<Object?> get props => [message];
}
class ServerFailure extends Failure {
  const ServerFailure([super.message = 'Wystąpił błąd serwera']);
}
class CacheFailure extends Failure {
  const CacheFailure([super.message = 'Wystąpił błąd pamięci podręcznej']);
}
class AuthFailure extends Failure {
  const AuthFailure([super.message = 'Wystąpił błąd uwierzytelniania']);
}