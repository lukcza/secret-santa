import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get_it/get_it.dart';
import 'package:secret_santa/core/router/app_router.dart';
import 'package:secret_santa/features/auth/domain/repositories/auth_repository.dart';
import 'package:secret_santa/features/auth/domain/repositories/auth_repository_impl.dart';
import 'package:secret_santa/features/auth/domain/usecases/get_current_user.dart';
import 'package:secret_santa/features/auth/domain/usecases/get_user_by_email.dart';
import 'package:secret_santa/features/auth/domain/usecases/get_user_by_uid.dart';
import 'package:secret_santa/features/auth/domain/usecases/login_user.dart';
import 'package:secret_santa/features/auth/domain/usecases/register_user.dart';
import 'package:secret_santa/features/auth/domain/usecases/sign_out_user.dart';
import 'package:secret_santa/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:secret_santa/features/groups/data/datasources/group_remote_data_source_impl.dart';
import 'package:secret_santa/features/groups/data/repositories/group_repositrory_impl.dart';
import 'package:secret_santa/features/groups/domain/usecases/create_group.dart';
import 'package:secret_santa/features/groups/domain/usecases/get_groups_participants.dart';
import 'package:secret_santa/features/groups/domain/usecases/get_user_groups.dart';
import 'package:secret_santa/features/groups/domain/usecases/get_user_groups_stream.dart';
import 'package:secret_santa/features/groups/presentation/bloc/group_bloc.dart';
import 'package:secret_santa/features/groups/data/datasources/group_remote_data_source.dart';
import 'package:secret_santa/features/groups/data/repositories/group_repository.dart';
import 'package:secret_santa/features/groups/domain/usecases/generate_group_code.dart';
import 'package:secret_santa/features/groups/domain/usecases/get_group_by_id.dart';
import 'package:secret_santa/features/groups/domain/usecases/get_group_by_invite_code.dart';
import 'package:secret_santa/features/groups/domain/usecases/get_group_code.dart';
import 'package:secret_santa/features/groups/domain/usecases/join_group.dart';
import 'package:secret_santa/features/groups/domain/usecases/leave_group.dart';
import 'package:secret_santa/features/groups/domain/usecases/update_group.dart';
import 'package:secret_santa/features/groups/domain/usecases/get_group_wishlist.dart';
import 'package:secret_santa/features/groups/domain/usecases/add_wishlist_item.dart';
import 'package:secret_santa/features/groups/domain/usecases/remove_wishlist_item.dart';
import 'package:secret_santa/features/home/presentation/bloc/home_bloc.dart';
import 'package:secret_santa/features/notifications/data/datasources/notification_remote_data_source.dart';
import 'package:secret_santa/features/notifications/data/datasources/notification_remote_data_source_impl.dart';
import 'package:secret_santa/features/notifications/data/repositories/notification_repository.dart';
import 'package:secret_santa/features/notifications/data/repositories/notification_repository_impl.dart';
import 'package:secret_santa/features/notifications/data/services/push_notification_service.dart';
import 'package:secret_santa/features/notifications/domain/usecases/create_notification.dart';
import 'package:secret_santa/features/notifications/domain/usecases/get_notifications_stream.dart';
import 'package:secret_santa/features/notifications/domain/usecases/get_unread_notifications_count.dart';
import 'package:secret_santa/features/notifications/domain/usecases/mark_all_notifications_as_read.dart';
import 'package:secret_santa/features/notifications/domain/usecases/mark_notification_as_read.dart';
import 'package:secret_santa/features/notifications/presentation/bloc/notification_bloc.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

final sl = GetIt.instance;

Future<void> init() async {
  sl.registerLazySingleton(() => FirebaseAuth.instance);
  sl.registerLazySingleton(() => FirebaseFirestore.instance);

  sl.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(firebaseAuth: sl(), firestore: sl()),
  );
  sl.registerLazySingleton<GroupRemoteDataSource>(
    () => GroupRemoteDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<GroupRepository>(
    () => GroupRepositoryImpl(remoteDataSource: sl(), firebaseAuth: sl()),
  );
  //Auth usecases
  sl.registerLazySingleton(() => LoginUser(sl()));
  sl.registerLazySingleton(() => RegisterUser(sl()));
  sl.registerLazySingleton(() => GetCurrentUser(sl()));
  sl.registerLazySingleton(() => SignOutUser(sl()));
  sl.registerLazySingleton(() => GetUserByEmail(sl()));
  sl.registerLazySingleton(() => GetUserByUid(sl()));
  //Home usecases
  sl.registerLazySingleton(() => GetUserGroupsStream(sl()));
  sl.registerLazySingleton(() => GetUserGroups(sl()));
  sl.registerLazySingleton(() => CreateGroup(sl()));
  sl.registerLazySingleton(() => JoinGroup(sl()));
  sl.registerLazySingleton(() => LeaveGroup(sl()));
  sl.registerLazySingleton(() => GetGroupCode(sl()));
  sl.registerLazySingleton(() => GetGroupById(sl()));
  sl.registerLazySingleton(() => GetGroupByInviteCode(sl()));
  sl.registerLazySingleton(() => UpdateGroup(sl()));
  sl.registerLazySingleton(() => GenerateGroupCode(sl()));
  sl.registerLazySingleton(() => GetGroupsParticipants(sl(), sl()));
  sl.registerLazySingleton(() => GetGroupWishlist(sl()));
  sl.registerLazySingleton(() => AddWishlistItem(sl()));
  sl.registerLazySingleton(() => RemoveWishlistItem(sl()));
  //Blocs
  //Auth Bloc
  sl.registerLazySingleton(
    () => AuthBloc(
      loginUser: sl(),
      registerUser: sl(),
      signOutUser: sl(),
      getCurrentUser: sl(),
    ),
  );
  //Home Bloc
  sl.registerLazySingleton(() => HomeBloc(getUserGroupsStream: sl()));
  //Groups Bloc
  sl.registerLazySingleton(
    () => GroupBloc(
      createGroup: sl(),
      joinGroup: sl(),
      getGroupByInviteCode: sl(),
      leaveGroup: sl(),
      updateGroup: sl(),
      generateGroupCode: sl(),
      getGroupsParticipants: sl(),
      getGroupWishlist: sl(),
      addWishlistItem: sl(),
      removeWishlistItem: sl(),
      getGroupById: sl(),
      createNotification: sl(),
      firebaseAuth: sl(),
    ),
  );
  sl.registerLazySingleton(() => AppRouter(authBloc: sl()));

  // --- Notifications ---
  sl.registerLazySingleton(() => FirebaseMessaging.instance);
  sl.registerLazySingleton<NotificationRemoteDataSource>(
    () => NotificationRemoteDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<NotificationRepository>(
    () => NotificationRepositoryImpl(
      remoteDataSource: sl(),
      firebaseAuth: sl(),
    ),
  );
  // Notification usecases
  sl.registerLazySingleton(() => GetNotificationsStream(sl()));
  sl.registerLazySingleton(() => MarkNotificationAsRead(sl()));
  sl.registerLazySingleton(() => MarkAllNotificationsAsRead(sl()));
  sl.registerLazySingleton(() => GetUnreadNotificationsCount(sl()));
  sl.registerLazySingleton(() => CreateNotification(sl()));
  // Notification Bloc
  sl.registerLazySingleton(
    () => NotificationBloc(
      getNotificationsStream: sl(),
      markNotificationAsRead: sl(),
      markAllNotificationsAsRead: sl(),
    ),
  );
  // Push Notification Service
  sl.registerLazySingleton(
    () => PushNotificationService(
      messaging: sl(),
      auth: sl(),
      firestore: sl(),
    ),
  );
}
