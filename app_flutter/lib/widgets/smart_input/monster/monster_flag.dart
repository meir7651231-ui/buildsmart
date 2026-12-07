/// FLAG — the construction-site "monster" keyboard ([MonsterKeyboard]).
///
/// OFF by default → every keyboard mount is byte-identical to before (the
/// legacy [BsKeyboard] renders). Enable for a demo / test build with
/// `--dart-define=MONSTER_KB=true`. `flutter test` does not forward
/// dart-defines, so tests use the host's `forceMonster:` escape hatch.
const bool kMonsterKb = bool.fromEnvironment('MONSTER_KB');
