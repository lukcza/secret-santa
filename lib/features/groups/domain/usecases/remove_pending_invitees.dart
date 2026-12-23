import 'package:fpdart/fpdart.dart';
import 'package:secret_santa/core/errors/failures.dart';
import 'package:secret_santa/features/groups/data/repositories/group_repository.dart';

/// Usuwa zaproszenia, których zaproszeni jeszcze nie potwierdzili.
class RemovePendingInvitees {
  final GroupRepository repository;
  RemovePendingInvitees(this.repository);
  Future<Either<Failure, void>> call(String groupId) {
    return repository.removePendingInvitees(groupId);
  }
}
