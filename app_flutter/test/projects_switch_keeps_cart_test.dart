// Regression: on the server path the projects board starts EMPTY with no active
// id (FirebaseSiteRepository.projects() == [] · activeProjectId() == ''). A
// project the user then adds was never made active, so `switchProject` found no
// outgoing project to stash the live cart onto and returned the incoming
// project's EMPTY snapshot — the screen loaded it and the cart was wiped
// (and saved empty). The live cart must survive: the first project adopts it.
import 'package:buildsmart/data/projects.dart';
import 'package:buildsmart/state/projects_engine.dart';
import 'package:buildsmart/state/smart_cart.dart';
import 'package:flutter_test/flutter_test.dart';

SmartCartLine _line(String key, int qty) => SmartCartLine(
      productKey: key,
      productName: 'ברז $key',
      productEmoji: '🚰',
      brandName: 'ליפסקי',
      brandPrice: 36,
      productQty: qty,
      accessories: const [],
    );

void main() {
  final cart = [_line('lip:A', 2), _line('lip:B', 5)];

  group('server-empty board', () {
    ProjectsNotifier board() {
      final n = ProjectsNotifier(seed: const [], activeId: '', persist: false);
      addTearDown(n.dispose);
      return n;
    }

    test('the first added project becomes the active one', () {
      final n = board();
      final id = n.addProject(name: 'בניין הדקל');
      expect(n.state.activeId, id,
          reason: 'otherwise no card is «פעיל עכשיו» and the cart is orphaned');
      expect(n.state.active.id, id);
    });

    test('a second project does not steal the active slot', () {
      final n = board();
      final first = n.addProject(name: 'א');
      n.addProject(name: 'ב');
      expect(n.state.activeId, first);
    });

    test('add → add → switch: the live cart is stashed on the first project '
        'and comes back on the return switch', () {
      final n = board();
      final first = n.addProject(name: 'א')!;
      final second = n.addProject(name: 'ב')!;

      final incoming = n.switchProject(second, outgoingCart: cart);
      expect(incoming, isEmpty, reason: 'the second project has no cart yet');
      expect(n.state.projects.firstWhere((p) => p.id == first).cart, cart,
          reason: 'the outgoing cart is kept on the project it belonged to');

      final back = n.switchProject(first);
      expect(back, cart, reason: 'switching back restores the 2 lines');
    });
  });

  test('no active project on the board: switching never returns an empty cart '
      'in place of the live one (the incoming project adopts it)', () {
    // An active id that names nothing — e.g. a board restored without it.
    final n = ProjectsNotifier(
        seed: kProjects, activeId: 'PRJ-GONE', persist: false);
    addTearDown(n.dispose);

    final target = kProjects.last.id;
    final incoming = n.switchProject(target, outgoingCart: cart);

    expect(incoming, cart,
        reason: 'the caller loads this into the live cart — it must not be []');
    expect(n.state.activeId, target);
    expect(n.state.active.cart, cart);
  });

  test('demo board (PRJ-1 active): adding a project keeps PRJ-1 active', () {
    final n = ProjectsNotifier(persist: false);
    addTearDown(n.dispose);
    n.addProject(name: 'אתר חדש');
    expect(n.state.activeId, kActiveProjectId);
  });
}
