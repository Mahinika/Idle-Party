import 'package:flutter/material.dart';

import '../../core/lpc_parts_credits.dart';
import '../game_theme.dart';
import '../kenney_button.dart';
import '../menu_chrome.dart';

/// LPC warrior paperdoll attributions (SETTINGS → ACCOUNT → Credits only).
class LpcCreditsScreen extends StatefulWidget {
  const LpcCreditsScreen({super.key, this.rowsForTest});

  /// Widget / golden tests pass preloaded rows to avoid flaky asset timing.
  final List<LpcCreditPartRow>? rowsForTest;

  /// Present once [lpc_parts_credits.csv] has been parsed (`list_<n>`).
  static ValueKey<String> loadedListKey(int rowCount) =>
      ValueKey('lpc_credits_list_$rowCount');

  static Future<void> open(
    BuildContext context, {
    List<LpcCreditPartRow>? rowsForTest,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => LpcCreditsScreen(rowsForTest: rowsForTest),
      ),
    );
  }

  @override
  State<LpcCreditsScreen> createState() => _LpcCreditsScreenState();
}

class _LpcCreditsScreenState extends State<LpcCreditsScreen> {
  late final Future<List<LpcCreditPartRow>> _rows;

  @override
  void initState() {
    super.initState();
    _rows = widget.rowsForTest != null
        ? Future<List<LpcCreditPartRow>>.value(widget.rowsForTest!)
        : LpcPartsCredits.load();
  }

  void _pop() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: Navigator.of(context).canPop(),
      child: Scaffold(
        backgroundColor: GameTheme.ink,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'CREDITS',
                  textAlign: TextAlign.center,
                  style: GameTheme.title(),
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Universal LPC layers shipped with the warrior paperdoll art.',
                  textAlign: TextAlign.center,
                  style: GameTheme.hint(),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: FutureBuilder<List<LpcCreditPartRow>>(
                  future: _rows,
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return Center(
                        child: Text(
                          'Could not load credits.',
                          style: GameTheme.readable(color: GameTheme.parchmentDim),
                        ),
                      );
                    }
                    final data = snap.data;
                    if (data == null) {
                      return const SizedBox.shrink();
                    }
                    return ListView.separated(
                      key: ValueKey('lpc_credits_list_${data.length}'),
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 88),
                      itemCount: data.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) =>
                          _CreditRow(row: data[index]),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: GameButton(
                  label: 'BACK',
                  primary: true,
                  onPressed: _pop,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreditRow extends StatefulWidget {
  const _CreditRow({required this.row});

  final LpcCreditPartRow row;

  @override
  State<_CreditRow> createState() => _CreditRowState();
}

class _CreditRowState extends State<_CreditRow> {
  bool _showUrlText = false;

  String get _partLabel => _displayPartTitle(widget.row);

  static String _displayPartTitle(LpcCreditPartRow row) {
    return switch (row.creditKey) {
      'arms/armour/plate/male' => 'Arm plate',
      'torso/armour/plate/male' => 'Chest plate',
      'torso/armour/leather' => 'Leather chest',
      'legs/armour/plate' => 'Leg plate',
      'legs/armour/plate/male' => 'Leg plate',
      'legs/pants/male' => 'Leg plate',
      'feet/boots/basic' => 'Basic boots',
      'arms/bracers' => 'Arm bracers',
      'shoulders/pauldrons' => 'Plate pauldrons',
      'shoulders/pauldrons/male' => 'Plate pauldrons',
      'hat/helmet/maximus' => 'Maximus helm',
      'torso/armour/leather' => 'Leather chest',
      _ => row.part,
    };
  }

  Future<void> _openLink() async {
    final link = widget.row.link.trim();
    if (link.isEmpty) {
      setState(() => _showUrlText = true);
      return;
    }
    final uri = Uri.tryParse(link);
    if (uri == null) {
      setState(() => _showUrlText = true);
      return;
    }
    final ok = await lpcCreditUrlOpener(uri);
    if (!ok && mounted) setState(() => _showUrlText = true);
  }

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final link = row.link.trim();
    return DecoratedBox(
      key: ValueKey('lpc_credit_row_${row.creditKey}'),
      decoration: MenuChrome.cardBox(inset: true),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_partLabel, style: GameTheme.section()),
            const SizedBox(height: 4),
            _labelValue('Author', row.authors),
            const SizedBox(height: 2),
            _labelValue('License', row.licence),
            const SizedBox(height: 2),
            if (link.isNotEmpty) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Link: ',
                    style: GameTheme.hint(),
                  ),
                  Expanded(
                    child: _showUrlText
                        ? SelectableText(
                            link,
                            style: GameTheme.readable(color: GameTheme.parchment),
                          )
                        : InkWell(
                            onTap: _openLink,
                            child: Text(
                              link,
                              style: GameTheme.readable(
                                color: GameTheme.torchHot,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ] else
              _labelValue('Link', '—'),
          ],
        ),
      ),
    );
  }

  Widget _labelValue(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label: ', style: GameTheme.hint()),
        Expanded(
          child: Text(
            value,
            style: GameTheme.readable(),
          ),
        ),
      ],
    );
  }
}