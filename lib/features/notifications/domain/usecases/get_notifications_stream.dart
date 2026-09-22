import 'package:secret_santa/features/notifications/data/repositories/notification_repository.dart';
import 'package:secret_santa/features/notifications/domain/entities/notification_entity.dart';

class GetNotificationsStream {
  final NotificationRepository repository;

  GetNotificationsStream(this.repository);

  Stream<List<NotificationEntity>> call() {
    return repository.getNotificationsStream();
  }
}
