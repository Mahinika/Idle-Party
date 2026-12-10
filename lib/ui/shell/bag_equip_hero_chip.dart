part of 'inventory_dock.dart';

class _EquipHeroChip extends StatelessWidget {
  const _EquipHeroChip({
    required this.hero,
    required this.candidate,
    required this.onTap,
    this.pairingStash,
    this.isBest = false,
    this.plannedUpgrade = false,
    this.plainEnglish = false,
  });

  final PartyHero hero;
  final EquipmentItem candidate;
  final VoidCallback onTap;
  final List<EquipmentItem>? pairingStash;
  final bool isBest;
  final bool plannedUpgrade;
  final bool plainEnglish;

  @override
  Widget build(BuildContext context) {
    final cmp = GameLogic.compareForHero(
      hero,
      candidate,
      pairingStash: pairingStash,
    );
    final reject = ClassProficiency.rejectReason(
      role: hero.gearAffinity,
      level: hero.level,
      item: candidate,
      specId: hero.specId,
    );
    final pctLabel = GearUpgradeCopy.percentLabel(
      GearScorer.comparePercentForHero(
        hero,
        candidate,
        pairingStash: pairingStash,
      ),
    );
    final cannotUse = reject != null || cmp.powerDelta <= -9000;
    final deltaColor = cannotUse
        ? GameTheme.parchmentDim
        : (cmp.powerDelta > 0
              ? GameTheme.clear
              : (cmp.powerDelta < 0
                    ? GameTheme.statDown
                    : GameTheme.parchmentDim));
    return Semantics(
      button: true,
      label: 'Equip on ${hero.displayName(plainEnglish: plainEnglish)}',
      child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: GameTheme.minTouch),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: cannotUse
                ? GameTheme.equipChipBlocked
                : (plannedUpgrade
                      ? GameTheme.equipChipUpgrade
                      : GameTheme.equipChipNeutral),
            borderRadius: BorderRadius.circular(3),
            border: Border.all(
              color: isBest
                  ? GameTheme.torchHot
                  : (plannedUpgrade ? GameTheme.clear : GameTheme.borderLit),
              width: isBest ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      hero.displayName(plainEnglish: plainEnglish),
                      maxLines: 2,
                      softWrap: true,
                      overflow: TextOverflow.fade,
                      style: GameTheme.hint(color: GameTheme.parchment),
                    ),
                  ),
                  if (isBest) ...[
                    const SizedBox(width: 3),
                    Text(
                      GearUpgradeCopy.bestBadgeLabel,
                      style: GameTheme.hint(color: GameTheme.torchHot),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              if (cannotUse)
                Text(
                  reject ?? 'Cannot use',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GameTheme.hint(color: GameTheme.accentWarn),
                )
              else ...[
                Text(
                  'AP${GameLogic.formatDelta(cmp.atkDelta)} '
                  'Armor${GameLogic.formatDelta(cmp.defDelta)} '
                  'STA${GameLogic.formatDelta(cmp.vitDelta)}',
                  style: GameTheme.hint(color: deltaColor),
                ),
                Text(
                  pctLabel.isEmpty
                      ? 'Score ${GameLogic.formatDelta(cmp.powerDelta)}'
                      : '${GearUpgradeCopy.arrowFor(cmp.powerDelta)}$pctLabel '
                            'Score ${GameLogic.formatDelta(cmp.powerDelta)}',
                  style: GameTheme.hint(
                    color: pctLabel.isEmpty
                        ? GameTheme.parchmentDim
                        : deltaColor,
                  ),
                ),
                if (plannedUpgrade && cmp.powerDelta > 0)
                  Text(
                    GearUpgradeCopy.upgradeBadgeLabel(
                      cmp.powerDelta,
                      compact: GearBagBadge.needsCompact(context, cmp.powerDelta),
                    ),
                    style: GameTheme.hint(color: GameTheme.clear),
                  ),
              ],
            ],
          ),
        ),
      ),
      ),
    );
  }
}
