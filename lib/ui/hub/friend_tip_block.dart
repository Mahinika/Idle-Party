import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/friend_referral.dart';
import '../../core/game_director.dart';
import '../game_theme.dart';
import '../kenney_button.dart';
import '../menu_chrome.dart';
import '../redeem_coupon_dialog.dart';

/// SCROLLS → EARN: share a Play link, or paste a friend's code.
class FriendTipBlock extends StatefulWidget {
  const FriendTipBlock({super.key, required this.director});

  final GameDirector director;

  static const Key tipKey = ValueKey('friend-tip');
  static const String haveCode = 'Have a code?';

  @override
  State<FriendTipBlock> createState() => _FriendTipBlockState();
}

class _FriendTipBlockState extends State<FriendTipBlock> {
  late final TextEditingController _code;

  @override
  void initState() {
    super.initState();
    _code = TextEditingController();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final md = widget.director.state.metaDepth;
    final used = md.friendInviteUsed.isNotEmpty;
    final own = md.friendCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Share your code. You get ${FriendReferral.ticketsPerFriend} Ad Tickets per friend, up to ${FriendReferral.maxFriends}.',
          style: GameTheme.section(color: GameTheme.parchmentDim),
        ),
        if (md.friendClaimsPaid > 0) ...[
          const SizedBox(height: 4),
          Text(
            'Friends ${md.friendClaimsPaid} · ${md.friendClaimsPaid * FriendReferral.ticketsPerFriend} Ad Tickets',
            style: GameTheme.section(color: GameTheme.torchHot),
          ),
        ],
        const SizedBox(height: 6),
        // Quiet outline: the free ticket above is the main action (F028).
        GameButton(
          key: FriendTipBlock.tipKey,
          label: 'INVITE A FRIEND',
          tip: 'Opens the share sheet. Messages, mail, Discord, and more.',
          style: GameButtonStyle.ghost,
          dense: true,
          onPressed: () => unawaited(widget.director.shareFriendInvite()),
        ),
        if (own.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'Your code $own',
            style: GameTheme.section(color: GameTheme.torchHot),
          ),
        ],
        const SizedBox(height: 6),
        if (used)
          Text(
            'Friend code already applied.',
            style: GameTheme.section(color: GameTheme.parchmentDim),
          )
        else
          // Most players never paste a code: fold it (audit F074).
          MenuChrome.fold(
            title: FriendTipBlock.haveCode,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: _codeField()),
                  const SizedBox(width: 8),
                  GameButton(
                    label: 'APPLY',
                    style: GameButtonStyle.grey,
                    expanded: false,
                    dense: true,
                    onPressed: () {
                      final raw = _code.text;
                      unawaited(() async {
                        await widget.director.applyFriendCode(raw);
                        if (!mounted) return;
                        if (widget
                            .director
                            .state
                            .metaDepth
                            .friendInviteUsed
                            .isNotEmpty) {
                          _code.clear();
                        }
                      }());
                    },
                  ),
                ],
              ),
            ],
          ),
        const SizedBox(height: 4),
        MenuChrome.textLink(
          label: 'REDEEM >',
          onPressed: () => showRedeemCouponDialog(context, widget.director),
        ),
      ],
    );
  }

  Widget _codeField() {
    return TextField(
      controller: _code,
      textCapitalization: TextCapitalization.characters,
      textInputAction: TextInputAction.done,
      autocorrect: false,
      enableSuggestions: false,
      style: GameTheme.readable(color: GameTheme.parchment),
      cursorColor: GameTheme.torchHot,
      onSubmitted: (raw) {
        _code.clear();
        unawaited(widget.director.applyFriendCode(raw));
      },
      decoration: InputDecoration(
        isDense: true,
        hintText: 'Friend code',
        hintStyle: GameTheme.section(color: GameTheme.parchmentDim),
        filled: true,
        fillColor: GameTheme.panelInset,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(GameTheme.radiusSm),
          borderSide: BorderSide(color: GameTheme.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(GameTheme.radiusSm),
          borderSide: BorderSide(color: GameTheme.torch),
        ),
      ),
    );
  }
}
