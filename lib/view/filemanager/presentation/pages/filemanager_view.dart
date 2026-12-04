import 'dart:io';

import 'package:file_picker/file_picker.dart' show PlatformFile;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:toastification/toastification.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/filemanager/domain/index.dart';
import 'package:employeeos/view/filemanager/presentation/index.dart';

class FilemanagerView extends StatefulWidget {
  const FilemanagerView({super.key});

  @override
  State<FilemanagerView> createState() => _FilemanagerViewState();
}

class _FilemanagerViewState extends State<FilemanagerView> {
  final _scrollController = ScrollController();
  bool _showingAllFavorites = false;

  /// Folder open in the table; uploads go here (null = root).
  FolderEntity? _currentFolder;

  late FilemanagerBloc _bloc;

  @override
  void initState() {
    super.initState();
    _bloc = FilemanagerInjection.createBloc();
    _bloc.add(FilemanagerLoadingEvent());
  }

  @override
  void dispose() {
    _scrollController.dispose();

    _bloc.close();
    super.dispose();
  }

  /// Runs upload via bloc and completes when the upload finishes.
  /// Returns true on success.
  Future<bool> _handleUpload(List<PickedFile> picked,
      {String? folderId}) async {
    if (picked.isEmpty) return false;
    _bloc.add(UploadFilesEvent(picked, folderId: folderId));
    final result = await _bloc.stream
        .where(
            (s) => s is FilemanagerLoaded || s is FilemanagerErrorActionState)
        .first;
    return result is FilemanagerLoaded;
  }

  /// Opens the upload dialog for [_currentFolder]. With [share], the shared
  /// files are prefilled and the share is cleared once they're uploaded.
  void _openUploadDialog(BuildContext context, {SharePayload? share}) {
    final state = _bloc.state;
    if (state is! FilemanagerLoaded) return;
    final folderId = _currentFolder?.id;
    final shareCubit = context.read<ShareCubit>();
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => BlocProvider.value(
        value: _bloc,
        child: UploadFilesDialog(
          initialFiles: share?.files.map(_toPlatformFile).toList() ?? const [],
          existingNames: state.items
              .whereType<FileItem>()
              .where((i) => i.file.folderId == folderId)
              .map((i) => i.file.name)
              .toSet(),
          onUpload: (picked) async {
            final ok = await _handleUpload(picked, folderId: folderId);
            // On failure the share stays, so the banner can retry. Skip the
            // clear if a newer share replaced this one meanwhile.
            if (ok && share != null && shareCubit.state.pending == share) {
              await shareCubit.clear();
            }
          },
        ),
      ),
    );
  }

  PlatformFile _toPlatformFile(SharedItem item) {
    final file = File(item.path);
    // Prefer the real size; the native side may report 0.
    final size = file.existsSync() ? file.lengthSync() : item.size;
    return PlatformFile(name: item.name, size: size, path: item.path);
  }

  Widget _buildShareBanner(BuildContext context, ShareState share) {
    final files = share.destination == ShareDestination.files
        ? share.pending?.files ?? const <SharedItem>[]
        : const <SharedItem>[];
    // Text-only shares never offer Files, but don't show an empty banner.
    if (files.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final count = files.length;
    // Folders are always the user's own (no shared folders), so every
    // folder is writable and the banner never needs to be disabled.
    return Material(
      color: theme.colorScheme.tertiary,
      child: InkWell(
        onTap: () => _openUploadDialog(context, share: share.pending),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
          child: Row(
            children: [
              Icon(Icons.upload_file, color: theme.scaffoldBackgroundColor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Upload $count shared file${count == 1 ? '' : 's'} here',
                      style: theme.textTheme.labelLarge
                          ?.copyWith(color: theme.scaffoldBackgroundColor),
                    ),
                    Text(
                      'To: ${_currentFolder?.name ?? 'File Manager (root)'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.scaffoldBackgroundColor
                              .withValues(alpha: 0.8)),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => context.read<ShareCubit>().clear(),
                child: Text(
                  'Cancel',
                  style: theme.textTheme.labelLarge
                      ?.copyWith(color: theme.scaffoldBackgroundColor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenHeight = MediaQuery.of(context).size.height;
    final wideScreen = MediaQuery.of(context).size.width > 700;
    final isPortrait =
        MediaQuery.of(context).orientation == Orientation.portrait;
    final isWideScreen = !isPortrait || wideScreen;

    return BlocProvider.value(
      value: _bloc,
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              controller: _scrollController,
              child: Padding(
                padding: EdgeInsets.only(
                    top: MediaQuery.of(context).padding.top + 16, bottom: 20),
                child: BlocConsumer<FilemanagerBloc, FilemanagerState>(
                  listenWhen: (previous, current) =>
                      current is FilemanagerActionState,
                  buildWhen: (previous, current) =>
                      current is! FilemanagerActionState,
                  listener: (context, state) {
                    if (state is FilemanagerErrorActionState) {
                      showCustomToast(
                        context: context,
                        type: ToastificationType.error,
                        title: 'Error',
                        description: state.message,
                      );
                    } else if (state is FilemanagerSuccessActionState) {
                      showCustomToast(
                        context: context,
                        type: ToastificationType.success,
                        title: state.message,
                      );
                    }
                  },
                  builder: (context, state) {
                    if (state is FilemanagerLoading) {
                      return const Center(
                        child: CircularProgressIndicator(),
                      );
                    } else if (state is FilemanagerError) {
                      return SizedBox(
                        height: screenHeight * .8,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Center(
                                child: EmptyContent(
                                  icon:
                                      'assets/icons/empty/ic-folder-empty.svg',
                                  title: 'Failed to load files',
                                ),
                              ),
                              const SizedBox(height: 12),
                              CustomTextButton(
                                onClick: () =>
                                    _bloc.add(FilemanagerLoadingEvent()),
                                backgroundColor: theme.colorScheme.tertiary,
                                padding: 1,
                                child: Text('Retry',
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: theme.scaffoldBackgroundColor,
                                    )),
                              ),
                            ],
                          ),
                        ),
                      );
                    } else if (state is FilemanagerLoaded) {
                      final items = state.items;
                      final favorites = items
                          .whereType<FileItem>()
                          .map((i) => i.file)
                          .where((f) => f.isFavorite)
                          .toList();
                      final allFiles = items
                          .whereType<FileItem>()
                          .map((i) => i.file)
                          .toList();
                      final recentIds = state.recentFileIds ?? [];
                      final recentFiles = recentIds.isEmpty
                          ? allFiles
                          : recentIds
                                  .map((id) => allFiles
                                      .cast<FileEntity?>()
                                      .firstWhere((f) => f?.id == id,
                                          orElse: () => null))
                                  .whereType<FileEntity>()
                                  .toList() +
                              allFiles
                                  .where((f) => !recentIds.contains(f.id))
                                  .toList();
                      final horizontalPadding = EdgeInsets.symmetric(
                          horizontal: isWideScreen ? 32 : 16.0);

                      if (_showingAllFavorites) {
                        return AllFavoritesSection(
                          favorites: favorites,
                          theme: theme,
                          horizontalPadding: horizontalPadding,
                          onBack: () =>
                              setState(() => _showingAllFavorites = false),
                          onFavoriteToggle: (fileId) =>
                              _bloc.add(ToggleFavoriteEvent(fileId)),
                          bloc: _bloc,
                        );
                      }

                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: isWideScreen ? 32 : 16.0),
                            child: FilemanagerHeader(
                              onUploadTap: () => _openUploadDialog(context),
                            ),
                          ),
                          const SizedBox(
                            height: 20,
                          ),
                          Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: isWideScreen ? 32 : 16.0),
                            child: Row(
                              children: [
                                Text(
                                  "Favorites",
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    color: theme.colorScheme.tertiary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Spacer(),
                                GestureDetector(
                                  onTap: () => setState(
                                      () => _showingAllFavorites = true),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text("View all",
                                          style: theme.textTheme.labelLarge),
                                      const SizedBox(
                                        width: 5,
                                      ),
                                      const Icon(
                                        Icons.arrow_forward_ios_rounded,
                                        size: 13,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(
                            height: 10,
                          ),
                          Padding(
                            padding:
                                EdgeInsets.only(left: isWideScreen ? 32 : 16.0),
                            child: FavoritesSection(
                              screenHeight: screenHeight,
                              favorites: favorites,
                              theme: theme,
                              onFavoriteToggle: (fileId) =>
                                  _bloc.add(ToggleFavoriteEvent(fileId)),
                            ),
                          ),
                          if (!isWideScreen) ...[
                            const SizedBox(
                              height: 10,
                            ),
                            StorageSection(theme: theme),
                            const SizedBox(
                              height: 15,
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16.0),
                              child: Text(
                                "Recent Files",
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  color: theme.colorScheme.tertiary,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(
                              height: 5,
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16.0),
                              child: RecentSection(
                                theme: theme,
                                files: recentFiles,
                                onFavoriteToggle: (fileId) => _bloc.add(
                                  ToggleFavoriteEvent(fileId),
                                ),
                              ),
                            ),
                          ],
                          isWideScreen
                              ? Padding(
                                  padding: const EdgeInsets.symmetric(
                                          horizontal: 16.0)
                                      .copyWith(right: isWideScreen ? 32 : 16),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        flex: 3,
                                        child: StorageSection(
                                          theme: theme,
                                          keepExpanded: true,
                                        ),
                                      ),
                                      const SizedBox(
                                        width: 10,
                                      ),
                                      Expanded(
                                        flex: 4,
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              "Recent Files",
                                              style: theme.textTheme.bodyLarge
                                                  ?.copyWith(
                                                color:
                                                    theme.colorScheme.tertiary,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                            const SizedBox(
                                              height: 10,
                                            ),
                                            RecentSection(
                                              theme: theme,
                                              files: recentFiles,
                                              onFavoriteToggle: (fileId) =>
                                                  _bloc.add(
                                                ToggleFavoriteEvent(fileId),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : const SizedBox.shrink(),
                          const SizedBox(
                            height: 20,
                          ),
                          Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: isWideScreen ? 32 : 16.0),
                            child: FileTableScreen(
                              bloc: _bloc,
                              items: items,
                              onFolderChanged: (folder) {
                                if (!mounted) return;
                                setState(() => _currentFolder = folder);
                              },
                              verticalScrollController: _scrollController,
                              screenWidth: MediaQuery.of(context).size.width,
                              onFavoriteToggle: (fileId) =>
                                  _bloc.add(ToggleFavoriteEvent(fileId)),
                            ),
                          )
                        ],
                      );
                    }
                    return Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.only(top: 50),
                      child: Text(
                        'No Data Available',
                        style: theme.textTheme.bodyLarge
                            ?.copyWith(color: theme.colorScheme.tertiary),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          // Sticky: outside the scroll view, so it stays while browsing.
          BlocBuilder<ShareCubit, ShareState>(builder: _buildShareBanner),
        ],
      ),
    );
  }
}
