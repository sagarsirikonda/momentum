import '../models/recovery_task_model.dart';
import 'recovery_task_library.dart';

class RecoveryEngine {
  const RecoveryEngine._();
  static const RecoveryEngine instance = RecoveryEngine._();

  /// Selects one recovery task template for the given level,
  /// excluding templates already assigned to the user.
  List<RecoveryTaskTemplate> selectTemplates({
    required int level,
    required Set<String> excludeTemplateIds,
  }) {
    final all = RecoveryTaskLibrary.forLevel(level);
    final fresh = all.where((t) => !excludeTemplateIds.contains(t.id)).toList();
    // Every template at this level in use? Reuse one rather than assign none.
    final pool = (fresh.isNotEmpty ? fresh : [...all])..shuffle();
    return pool.take(1).toList();
  }
}
