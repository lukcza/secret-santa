import 'package:equatable/equatable.dart';

abstract class HomeEvent extends Equatable{
  const HomeEvent();

  @override
  List<Object?> get props => [];
}
class HomeGetUserGroupsEvent extends HomeEvent {
  const HomeGetUserGroupsEvent();

  @override
  List<Object?> get props => [];
}