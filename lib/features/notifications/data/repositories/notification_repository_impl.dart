import 'package:firebase_auth/firebase_auth.dart';
import 'package:fpdart/fpdart.dart';
import 'package:secret_santa/core/errors/failures.dart';
import 'package:secret_santa/features/notifications/data/datasources/notification_remote_data_source.dart';
import 'package:secret_santa/features/notifications/data/models/notification_model.dart';
import 'package:secret_santa/features/notifications/data/repositories/notification_repository.dart';
import 'package:secret_santa/features/notifications/domain/entities/notification_entity.dart';

class NotificationRepositoryImpl implements NotificationRepository {
  final NotificationRemoteDataSource _remoteDataSource;
  final FirebaseAuth _firebaseAuth;

  NotificationRepositoryImpl({
    required NotificationRemoteDataSource remoteDataSource,
    required FirebaseAuth firebaseAuth,
  })  : _remoteDataSource = remoteDataSource,
        _firebaseAuth = firebaseAuth;

  @override
  Stream<List<NotificationEntity>> getNotificationsStream() {
    final userId = _firebaseAuth.currentUser?.uid;
    if (userId == null) {
      return Stream.error('User not authenticated');
    }
    return _remoteDataSource.getNotificationsStream(userId);
  }

  @override
  Future<Either<Failure, void>> markAsRead(String notificationId) async {
    try {
      await _remoteDataSource.markAsRead(notificationId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> markAllAsRead() async {
    try {
      final userId = _firebaseAuth.currentUser?.uid;
      if (userId == null) {
        return const Left(ServerFailure('User not authenticated'));
      }
      await _remoteDataSource.markAllAsRead(userId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> createNotification(
    NotificationEntity notification,
  ) async {
    try {
      await _remoteDataSource.createNotification(
        NotificationModel.fromEntity(notification),
      );
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> deleteNotification(
    String notificationId,
  ) async {
    try {
      await _remoteDataSource.deleteNotification(notificationId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, int>> getUnreadCount() async {
    try {
      final userId = _firebaseAuth.currentUser?.uid;
      if (userId == null) {
        return const Left(ServerFailure('User not authenticated'));
      }
      final count = await _remoteDataSource.getUnreadCount(userId);
      return Right(count);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }
}
