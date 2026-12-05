import 'package:cliplingo/app/app_routes.dart';
import 'package:cliplingo/app/di.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/failure_message.dart';
import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/widgets/error_view.dart';
import 'package:cliplingo/core/widgets/loading_view.dart';
import 'package:cliplingo/features/clip_import/presentation/cubit/clip_import_cubit.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_import_empty.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_import_selected.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_preview_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Route `/`. Provides [ClipImportCubit] and renders [ClipImportView].
class ClipImportPage extends StatelessWidget {
  const ClipImportPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<ClipImportCubit>(),
      child: const ClipImportView(),
    );
  }
}

class ClipImportView extends StatefulWidget {
  const ClipImportView({super.key});

  @override
  State<ClipImportView> createState() => _ClipImportViewState();
}

class _ClipImportViewState extends State<ClipImportView> {
  final _playerKey = GlobalKey<ClipPreviewPlayerState>();

  @override
  Widget build(BuildContext context) {
    return BlocListener<ClipImportCubit, ClipImportState>(
      listenWhen: (previous, current) =>
          previous.status != ClipImportStatus.confirmed &&
          current.status == ClipImportStatus.confirmed,
      listener: _handleConfirmed,
      child: Scaffold(
        appBar: AppBar(title: Text(context.l10n.clipImportTitle)),
        body: SafeArea(
          child: BlocBuilder<ClipImportCubit, ClipImportState>(
            builder: _buildBody,
          ),
        ),
      ),
    );
  }

  Future<void> _handleConfirmed(
    BuildContext context,
    ClipImportState state,
  ) async {
    _playerKey.currentState?.pause();
    final cubit = context.read<ClipImportCubit>();
    await context.push(AppRoutes.clipTranscript, extra: state.clip);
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
