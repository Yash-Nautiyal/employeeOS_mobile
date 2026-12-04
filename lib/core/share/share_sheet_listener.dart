import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:toastification/toastification.dart';

import 'package:employeeos/core/index.dart';

/// Sends a pending share to its section: straight there when a destination
/// is already set (Android share target, or picked earlier), otherwise via
/// the "Send to" sheet.
///
/// Wraps the `/app` shell, which only exists once the user is signed in and
/// past the splash redirect. So cold start, warm start and "signed out, then
/// logged in" all end up here, and the sheet never races the router.
class ShareSheetListener extends StatefulWidget {
  const ShareSheetListener({super.key, required this.child});

  final Widget child;

  @override
  State<ShareSheetListener> createState() => _ShareSheetListenerState();
}

class _ShareSheetListenerState extends State<ShareSheetListener> {
  bool _sheetOpen = false;

  @override
  void initState() {
    super.initState();
    // A share may already be pending when the shell first appears.
    WidgetsBinding.instance.addPostFrameCallback((_) => _routeShare());
  }

  Future<void> _routeShare() async {
    // An open sheet closes itself when a destination gets set; its result
    // then routes the share below.
    if (!mounted || _sheetOpen) return;
    final shareCubit = context.read<ShareCubit>();
    final share = shareCubit.state;
    if (share.pending == null) return;
    if (context.read<AuthBloc>().state is! Authenticated) return;

    if (share.destination != null) {
      GoRouter.of(context).go(share.destination!.route);
      return;
    }

    _sheetOpen = true;
    final destination = await showModalBottomSheet<ShareDestination>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _SendToSheet(),
    );
    _sheetOpen = false;
    if (!mounted) return;

    if (destination == null) {
      await shareCubit.clear();
    } else if (shareCubit.state.destination == null) {
      shareCubit.chooseDestination(destination); // the listener routes it
    } else {
      _routeShare(); // set while the sheet was open: a newer, preset share
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ShareCubit, ShareState>(
      listenWhen: (previous, current) =>
          previous.pending != current.pending ||
          previous.destination != current.destination,
      listener: (_, __) => _routeShare(),
      child: widget.child,
    );
  }
}

class _SendToSheet extends StatelessWidget {
  const _SendToSheet();

  @override
  Widget build(BuildContext context) {
    // Rebuilds if a newer share replaces the pending one while open.
    final payload = context.watch<ShareCubit>().state.pending;
    final textOnly = payload != null && payload.files.isEmpty;
    final fileCount = payload?.files.length ?? 0;

    return BlocListener<ShareCubit, ShareState>(
      // A newer share arrived with its section already chosen: close.
      listenWhen: (_, current) => current.destination != null,
      listener: (context, share) {
        // Already closing (user tapped): popping again would pop the page.
        if (ModalRoute.of(context)?.isCurrent ?? false) {
          Navigator.of(context).pop(share.destination);
        }
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child:
                Text('Send to', style: Theme.of(context).textTheme.titleLarge),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
              textOnly
                  ? 'Shared text'
                  : '$fileCount ${fileCount == 1 ? 'file' : 'files'}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          _option(context, ShareDestination.chat, Icons.chat_bubble_outline,
              'Chat'),
          if (!textOnly) ...[
            _option(context, ShareDestination.files, Icons.folder_outlined,
                'Files'),
            _option(context, ShareDestination.kanban,
                Icons.view_kanban_outlined, 'Kanban'),
          ],
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _option(BuildContext context, ShareDestination destination,
      IconData icon, String label) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      onTap: () => Navigator.of(context).pop(destination),
    );
  }
}

/// App-wide share upkeep, mounted above the router so it works signed out:
/// toasts files a share had to leave out, and drops the pending share (and
/// its cached files) when the user signs out.
class ShareAppListener extends StatefulWidget {
  const ShareAppListener({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  /// The router's root navigator; its overlay hosts the toast.
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<ShareAppListener> createState() => _ShareAppListenerState();
}

class _ShareAppListenerState extends State<ShareAppListener> {
  late bool _wasSignedIn = context.read<AuthBloc>().state is Authenticated;

  void _showSkipped(BuildContext context, ShareState share) {
    final navigator = widget.navigatorKey.currentState;
    if (navigator == null) {
      // Router not built yet; try again next frame.
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _showSkipped(context, share));
      return;
    }
    final kept = share.pending != null;
    showCustomToast(
      context: navigator.context,
      overlayState: navigator.overlay,
      type: ToastificationType.error,
      title: kept
          ? "Some shared files can't be sent"
          : "Shared ${share.skipped.length == 1 ? 'file' : 'files'} can't be sent",
      description: ShareLimits.describe(share.skipped),
    );
    context.read<ShareCubit>().skippedShown();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<ShareCubit, ShareState>(
          listenWhen: (previous, current) =>
              current.skipped.isNotEmpty && previous.skipped != current.skipped,
          listener: _showSkipped,
        ),
        BlocListener<AuthBloc, AuthState>(
          // Sign-out goes Authenticated -> AuthLoading -> Unauthenticated, so
          // remember sign-in instead of comparing neighbouring states.
          listener: (context, auth) {
            if (auth is Authenticated) {
              _wasSignedIn = true;
            } else if (auth is Unauthenticated && _wasSignedIn) {
              _wasSignedIn = false;
              context.read<ShareCubit>().clear();
            }
          },
        ),
      ],
      child: widget.child,
    );
  }
}
