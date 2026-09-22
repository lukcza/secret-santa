import 'package:fpdart/fpdart.dart';
import 'package:secret_santa/core/errors/failures.dart';
import 'package:secret_santa/features/notifications/data/repositories/notification_repository.dart';
import 'package:secret_santa/features/notifications/domain/entities/notification_entity.dart';

class CreateNotification {
  final NotificationRepository repository;

  CreateNotification(this.repository);

  Future<Either<Failure, void>> call(NotificationEntity notification) {
    return repository.createNotification(notification);
  }
}
