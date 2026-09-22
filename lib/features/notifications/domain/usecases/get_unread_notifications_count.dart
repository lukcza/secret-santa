import 'package:fpdart/fpdart.dart';
import 'package:secret_santa/core/errors/failures.dart';
import 'package:secret_santa/features/notifications/data/repositories/notification_repository.dart';

class GetUnreadNotificationsCount {
  final NotificationRepository repository;

  GetUnreadNotificationsCount(this.repository);

  Future<Either<Failure, int>> call() {
    return repository.getUnreadCount();
  }
}
