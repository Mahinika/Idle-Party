import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/today_board.dart';
import 'package:idle_party/models/mission.dart';
import 'package:idle_party/ui/shell/home/home_catalog.dart';

Mission _m(String id, {int progress = 0, bool claimed = false}) => Mission(
  id: id,
  type: MissionType.defeatEnemies,
  title: 'Quest $id',
  target: 5,
  progress: progress,
  goldReward: 10,
  essenceReward: 0,
  claimed: claimed,
);

GameState _afterBoss() =>
    GameLogic.createInitialState().copyWith(bossVictories: 1);

TodayRow? _row(GameState s, TodayItem item) {
  for (final r in TodayBoard.rows(s)) {
    if (r.item == item) return r;
  }
  return null;
}

void main() {
  test('hidden before the first boss', () {
    expect(TodayBoard.visible(GameLogic.createInitialState()), isFalse);
  });

  test('vault: fill, ready, claimed', () {
    final s = _afterBoss();
    final fill = _row(s, TodayItem.vault)!;
    expect(fill.ready, isFalse);
    expect(fill.status, startsWith('Clear a floor'));

    final ready = s.copyWith(
      metaDepth: s.metaDepth.copyWith(
        dailyVaultClears: GameLogic.dailyVaultClearTarget,
      ),
    );
    final r = _row(ready, TodayItem.vault)!;
    expect(r.ready, isTrue);
    expect(r.action, 'CLAIM');
    expect(r.status, contains(GameLogic.checkInPayout(ready).name));
    expect(TodayBoard.badge(ready), isTrue);

    final claimed = s.copyWith(
      metaDepth: s.metaDepth.copyWith(dailyVaultClaimed: true),
    );
    final c = _row(claimed, TodayItem.vault)!;
    expect(c.done, isTrue);
    expect(c.action, isNull);
    expect(c.status, contains('Tomorrow'));
  });

  test('quests: ready count, progress, all claimed', () {
    final base = _afterBoss();
    final ready = base.copyWith(
      missions: [_m('a', progress: 5), _m('b', progress: 5), _m('c')],
    );
    final r = _row(ready, TodayItem.quests)!;
    expect(r.status, '2 ready to claim.');
    expect(r.ready, isTrue);

    final some = base.copyWith(
      missions: [_m('a', progress: 5, claimed: true), _m('b')],
    );
    expect(_row(some, TodayItem.quests)!.status, '1/2 claimed.');

    final all = base.copyWith(
      missions: [
        _m('a', progress: 5, claimed: true),
        _m('b', progress: 5, claimed: true),
      ],
    );
    final a = _row(all, TodayItem.quests)!;
    expect(a.done, isTrue);
    expect(a.action, isNull);
  });

  test('summary counts done rows', () {
    const rows = [
      TodayRow(
        item: TodayItem.vault,
        title: 'Daily Vault',
        status: '',
        done: true,
        ready: false,
      ),
      TodayRow(
        item: TodayItem.quests,
        title: 'Quests',
        status: '',
        done: false,
        ready: false,
      ),
    ];
    expect(TodayBoard.summary(rows), '1/2 done');
  });

  test('MENU has one TODAY tile; the rail chips stay', () {
    final menu = HomeCatalog.of(HomePlace.menuGrid).map((e) => e.id).toList();
    expect(menu.where((id) => id == 'menu_today'), hasLength(1));
    final rails = [
      ...HomeCatalog.of(HomePlace.leftRail),
      ...HomeCatalog.of(HomePlace.rightRail),
    ].map((e) => e.id);
    expect(rails, containsAll(['quests', 'vault', 'daily']));
  });

  test('daily quest line names the job, progress and pay', () {
    final s = _afterBoss().copyWith(missions: [_m('a', progress: 2), _m('b')]);
    expect(
      TodayBoard.dailyQuestLine(s),
      'Quest a (2/5) · +10 gold',
    );
    final done = s.copyWith(missions: [_m('a', progress: 5), _m('b')]);
    expect(TodayBoard.dailyQuestLine(done), isEmpty);
    final claimed = s.copyWith(missions: [_m('a', claimed: true)]);
    expect(TodayBoard.dailyQuestLine(claimed), isEmpty);
    expect(
      TodayBoard.dailyQuestLine(_afterBoss().copyWith(missions: [])),
      isEmpty,
    );
  });
}
