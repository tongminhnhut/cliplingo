import 'dart:async';

import 'package:cliplingo/app/app_routes.dart';
import 'package:cliplingo/app/di.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/failure_message.dart';
import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/widgets/error_view.dart';
import 'package:cliplingo/core/widgets/glass/glass_background.dart';
import 'package:cliplingo/core/widgets/loading_view.dart';
import 'package:cliplingo/features/clip_import/presentation/cubit/clip_import_cubit.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_import_empty.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_import_selected.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_preview_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Route `/clip` (`AppRoutes.importClip`). Provides [ClipImportCubit] and
/// renders [ClipImportView].
class ClipImportPage extends StatelessWidget {
  const ClipImportPage({this.autoPick = false, super.key});

  /// When true, the picker opens once on arrival, and cancelling that first
  /// pick with no clip pops back to Home (TASK-005 FR8, AC10). The router
  /// passes true.
  final bool autoPick;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<ClipImportCubit>(),
      child: ClipImportView(autoPick: autoPick),
    );
  }
}

class ClipImportView extends StatefulWidget {
  const ClipImportView({this.autoPick = false, super.key});

  /// See [ClipImportPage.autoPick]. Defaults to false so existing callers
  /// (and widget tests that build this View directly) are unaffected.
  final bool autoPick;

  @override
  State<ClipImportView> createState() => _ClipImportViewState();
}

class _ClipImportViewState extends State<ClipImportView> {
  final _playerKey = GlobalKey<ClipPreviewPlayerState>();

  /// True from the moment this instance's auto-pick starts until its first
  /// result lands (success, failure or cancel). Only that first result can
  /// pop the route (FR8, AC10, R5): a later manual retry's cancel (e.g.
  /// after a pick failure) does not pop, because this flag is cleared as
  /// soon as the first `picking` resolves, before any retry can start a new
  /// `picking`.
  bool _awaitingAutoPickResult = false;

  @override
  void initState() {
    super.initState();
    if (widget.autoPick) {
      final cubit = context.read<ClipImportCubit>();
      if (cubit.state.status == ClipImportStatus.initial &&
          cubit.state.clip == null) {
        _awaitingAutoPickResult = true;
        unawaited(cubit.pickClip());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<ClipImportCubit, ClipImportState>(
          listenWhen: (previous, current) =>
              previous.status != ClipImportStatus.confirmed &&
              current.status == ClipImportStatus.confirmed,
          listener: _handleConfirmed,
        ),
        BlocListener<ClipImportCubit, ClipImportState>(
          listenWhen: (previous, current) =>
              _awaitingAutoPickResult &&
              previous.status == ClipImportStatus.picking &&
              current.status != ClipImportStatus.picking,
          listener: _handleAutoPickResult,
        ),
      ],
      child: GlassBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(title: Text(context.l10n.clipImportTitle)),
          body: SafeArea(
            child: BlocBuilder<ClipImportCubit, ClipImportState>(
              builder: _buildBody,
            ),
          ),
        ),
      ),
    );
  }

  /// The first auto-pick result (FR8): pops back to Home only when it ended
  /// in a cancel with no clip ever selected (AC10). A success leaves the
  /// user on this screen with the picked clip; a failure shows `ErrorView`
  /// (AC11, unchanged).
  void _handleAutoPickResult(BuildContext context, ClipImportState state) {
    _awaitingAutoPickResult = false;
    if (state.status == ClipImportStatus.initial &&
        state.clip == null &&
        context.canPop()) {
      context.pop();
    }
  }

  Future<void> _handleConfirmed(
    BuildContext context,
    ClipImportState state,
  ) async {
    _playerKey.currentState?.pause();
    final cubit = context.read<ClipImportCubit>();
    await context.push(AppRoutes.clipLesson, extra: state.clip);
    if (!context.mounted) return;
    cubit.confirmationHandled();
  }

  Widget _buildBody(BuildContext context, ClipImportState state) {
    final cubit = context.read<ClipImportCubit>();
    final clip = state.clip;
    return switch (state.status) {
      ClipImportStatus.picking => const LoadingView(),
      ClipImportStatus.failure => ErrorView(
        message: (state.failure ?? const UnknownFailure()).toMessage(
          context.l10n,
        ),
        retryLabel: state.failure is UnplayableClipFailure
            ? context.l10n.clipImportChooseAnotherButton
            : null,
        onRetry: cubit.pickClip,
      ),
      ClipImportStatus.selected ||
      ClipImportStatus.confirmed when clip != null => ClipImportSelected(
        playerKey: _playerKey,
        clip: clip,
        duration: state.duration,
      ),
      ClipImportStatus.initial ||
      ClipImportStatus.selected ||
      ClipImportStatus.confirmed => ClipImportEmpty(onChoose: cubit.pickClip),
    };
  }
}
