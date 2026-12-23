import 'package:fpdart/fpdart.dart';
import 'package:secret_santa/core/errors/failures.dart';
import 'package:secret_santa/features/groups/data/repositories/group_repository.dart';

/// Saves a draw: writes only `matches`, and only if the draw still covers
/// exactly the current participants.
class ConfirmDraw {
  final GroupRepository repository;
  ConfirmDraw(this.repository);
  Future<Either<Failure, void>> call(
    String groupId,
    Map<String, String> matches,
  ) {
    return repository.confirmDraw(groupId, matches);
  }
}
