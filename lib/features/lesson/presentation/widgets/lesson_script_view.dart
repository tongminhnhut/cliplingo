import 'dart:async';

import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/failure_message.dart';
import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/core/widgets/glass/glass_card.dart';
import 'package:cliplingo/features/lesson/domain/entities/clip_lesson.dart';
import 'package:cliplingo/features/lesson/presentation/cubit/lesson_cubit.dart';
import 'package:cliplingo/features/lesson/presentation/widgets/lesson_failure_banner.dart';
import 'package:cliplingo/features/lesson/presentation/widgets/lesson_line_tile.dart';
import 'package:cliplingo/features/lesson/presentation/widgets/lesson_vocab_section.dart';
import 'package:flutter/material.dart';

/// The synced script (TASK-004 spec FR4-FR7, plan item #6): a top slot
/// (generating strip / [failure] banner / nothing) pinned above the
/// script and capped at half the available height (review round 2, m8),
/// then one `LessonLineTile` per line in a non-lazy
/// `SingleChildScrollView` + `Column` (spec A10), then the "New words"
/// section only when [status] is [LessonStatus.ready]. Auto-scrolls the
/// active line into view within its own scroll area, so the top slot
/// (including "Try again" on a lesson-generation failure) stays reachable
/// during playback.
class LessonScriptView extends StatefulWidget {
  const LessonScriptView({
    required this.lines,
    required this.activeIndex,
    required this.vocabulary,
    required this.status,
    this.failure,
    this.onRetry,
    super.key,
  });

  final List<LessonLine> lines;
  final int? activeIndex;
  final List<VocabEntry> vocabulary;

  /// One of `generating`, `ready`, `lessonFailure`.
  final LessonStatus status;

  /// Set when [status] is `lessonFailure`.
  final Failure? failure;

  /// Re-runs only the lesson call (spec FR10).
  final VoidCallback? onRetry;

  @override
  State<LessonScriptView> createState() => _LessonScriptViewState();
}

class _LessonScriptViewState extends State<LessonScriptView> {
  List<GlobalKey> _lineKeys = const [];

  @override
  void initState() {
    super.initState();
    _syncKeys();
    _scheduleScrollToActive();
  }

  @override
  void didUpdateWidget(LessonScriptView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncKeys();
    // Re-run when the active index changes, and also when the lines are
    // replaced (generating -> ready): every tile grows (pinyin/translation
    // rows appear) while activeIndex can stay the same, which can push the
    // active line out of view until the next index change (review m3,
    // spec AC25). `lines` is a new list on every such replacement and the
    // same reference otherwise (see LessonCubit), so reference inequality
    // is enough and avoids a deep list comparison on every rebuild.
    if (widget.activeIndex != oldWidget.activeIndex ||
        !identical(widget.lines, oldWidget.lines)) {
      _scheduleScrollToActive();
    }
  }

  void _syncKeys() {
    if (_lineKeys.length != widget.lines.length) {
      _lineKeys = List.generate(widget.lines.length, (_) => GlobalKey());
    }
  }

  /// Auto-scrolls the active line into view after the frame that shows it
  /// (spec FR4, A10). Jumps instead of animating when the platform
  /// requests reduced motion (spec NFR7).
  void _scheduleScrollToActive() {
    final index = widget.activeIndex;
    if (index == null || index < 0 || index >= _lineKeys.length) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final lineContext = _lineKeys[index].currentContext;
      if (lineContext == null) return;
      final disableAnimations = MediaQuery.disableAnimationsOf(lineContext);
      unawaited(
        Scrollable.ensureVisible(
          lineContext,
          alignment: 0.3,
          duration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 250),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // The top slot (generating strip / lesson-failure banner) is pinned
    // above the lines' own scroll area, capped at half the available
    // height. Round 1 (M1) put it inside the same scroll view as the
    // lines, but auto-scrolling to the active line then pushed it off
    // screen once playback moved past the first line or two, hiding
    // "Try again" during a lesson-generation failure (review round 2, m8).
    // The cap keeps it from ever overflowing on its own (it scrolls
    // internally if it is ever taller than that), while the lines and the
    // vocabulary section keep scrolling in their own `Expanded` region
    // (spec NFR7 / AC25, review M1, kept intact).
    return LayoutBuilder(
      builder: (context, constraints) {
        return Column(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight.isFinite
                    ? constraints.maxHeight * 0.5
                    : double.infinity,
              ),
              child: SingleChildScrollView(
                child: _TopSlot(
                  status: widget.status,
                  failure: widget.failure,
                  onRetry: widget.onRetry,
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: Spacing.s8),
                child: Column(
                  children: [
                    const SizedBox(height: Spacing.s8),
                    for (var i = 0; i < widget.lines.length; i++)
                      LessonLineTile(
                        key: _lineKeys[i],
                        line: widget.lines[i],
                        isActive: widget.activeIndex == i,
                      ),
                    if (widget.status == LessonStatus.ready)
                      LessonVocabSection(entries: widget.vocabulary),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Generating strip / lesson-failure banner / nothing, above the script
/// (spec FR6, FR10, "Design").
class _TopSlot extends StatelessWidget {
  const _TopSlot({required this.status, this.failure, this.onRetry});

  final LessonStatus status;
  final Failure? failure;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return switch (status) {
      LessonStatus.generating => GlassCard(
        margin: const EdgeInsets.fromLTRB(
          Spacing.s16,
          Spacing.s8,
          Spacing.s16,
          0,
        ),
        padding: const EdgeInsets.all(Spacing.s16),
        child: Column(
          children: [
            const LinearProgressIndicator(),
            const SizedBox(height: Spacing.s8),
            Text(
              l10n.lessonPreparingTranslations,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
      LessonStatus.lessonFailure => LessonFailureBanner(
        message: (failure ?? const UnknownFailure()).toMessage(l10n),
        onRetry: onRetry,
      ),
      LessonStatus.initial ||
      LessonStatus.transcribing ||
      LessonStatus.noSpeech ||
      LessonStatus.transcriptionFailure ||
      LessonStatus.ready => const SizedBox.shrink(),
    };
  }
}
