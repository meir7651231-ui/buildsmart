/// FLAG — the construction-site "monster" keyboard ([MonsterKeyboard]).
///
/// OFF by default → every keyboard mount is byte-identical to before (the
/// legacy [BsKeyboard] renders). Enable for a demo / test build with
/// `--dart-define=MONSTER_KB=true` (`flutter test --dart-define=MONSTER_KB=true`
/// forwards it too). The host's `forceMonster:` parameter is just a
/// convenience so individual tests can opt in without a define.
const bool kMonsterKb = bool.fromEnvironment('MONSTER_KB');
