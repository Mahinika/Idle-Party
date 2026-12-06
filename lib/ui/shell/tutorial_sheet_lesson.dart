import 'package:flutter/material.dart';

import '../../core/game_director.dart';
import '../../core/menu_router.dart';
import '../../core/tutorial_lessons.dart';
import '../game_theme.dart';
import '../kenney_button.dart';

/// One-line building lesson inside an open sheet — no modal over the list.
class TutorialSheetLessonLine extends StatelessWidget {
  const TutorialSheetLessonLine({
    super.key,
    required this.director,
    required this.router,
  });

  final GameDirector director;
  final MenuRouter router;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([director, router]),
      builder: (context, _) {
        final lesson = TutorialLessons.inlineSheetLesson(
          director.state,
          router,
        );
        if (lesson == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  lesson.text,
                  style: GameTheme.readable(color: GameTheme.torchHot),
                ),
              ),
              SizedBox(
                width: GameTheme.minTouch,
                height: GameTheme.minTouch,
                child: Center(
                  child: GameButton(
                    label: 'OK',
                    dense: true,
                    expanded: false,
                    onPressed: () => director.dismissTutorialTip(lesson.id),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}