import 'package:fpdart/fpdart.dart';
import 'package:secret_santa/core/errors/failures.dart';
import 'package:secret_santa/features/groups/data/repositories/group_repository.dart';

/// Dopisuje zaproszonych e-mailem bez nadpisywania całego dokumentu grupy.
class AddInvitees {
  final GroupRepository repository;
  AddInvitees(this.repository);
  Future<Either<Failure, void>> call(String groupId, List<String> emails) {
    return repository.addInvitees(groupId, emails);
  }
}
