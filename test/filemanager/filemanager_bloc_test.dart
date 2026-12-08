import 'dart:async';

import 'package:employeeos/view/filemanager/domain/index.dart';
import 'package:employeeos/view/filemanager/presentation/bloc/filemanager_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

FileEntity file(String id, {String? folderId, bool fav = false}) => FileEntity(
      id: id,
      name: '$id.pdf',
      path: '/$id',
      createdAt: DateTime(2026),
      isFavorite: fav,
      folderId: folderId,
    );

FolderEntity folder(String id) =>
    FolderEntity(id: id, name: 'Folder $id', createdAt: DateTime(2026), fileCount: 0);

class _Repo implements FilemanagerRepository {
  List<FilemanagerItem> items = [];
  final failIds = <String>{};
  final held = <String, Completer<void>>{};
  final calls = <String>[];
  bool recentFails = false;

  Future<void> _step(String op, String id) async {
    calls.add('$op:$id');
    final h = held[op];
    if (h != null) await h.future;
    if (failIds.contains(id)) throw Exception('fail $id');
  }

  void hold(String op) => held[op] = Completer<void>();
  void release(String op) => held.remove(op)!.complete();

  @override
  Future<List<FilemanagerItem>> fetchFiles() async => items;
  @override
  Future<List<String>> getRecentFileIds() async {
    if (recentFails) throw Exception('recent');
    return ['f1'];
  }

  @override
  Future<void> deleteFile(String fileId) => _step('deleteFile', fileId);
  @override
  Future<void> deleteFolder(String folderId) => _step('deleteFolder', folderId);
  @override
  Future<void> moveFileToFolder(String fileId, String folderId) =>
      _step('move', fileId);
  @override
  Future<void> moveFileToRoot(String fileId) => _step('root', fileId);
  @override
  Future<void> toggleFavoriteFile(String fileId, bool currentlyFavorited) =>
      _step('fav', fileId);
  @override
  Future<void> addTag(String fileId, String tagName,
          {required bool isPersonal}) =>
      _step('tag', fileId);
  @override
  Future<void> deleteTag(String fileId, String tagName,
          {required bool isPersonal}) =>
      _step('untag', fileId);
  @override
  Future<void> addShareParticipant(String fileId, SharedUser user) =>
      _step('share', fileId);
  @override
  Future<void> removeShareParticipant(String fileId, String userId) =>
      _step('unshare', fileId);
  @override
  Future<List<FileEntity>> uploadFiles(List<PickedFile> files,
      {String? folderId}) async {
    await _step('upload', files.first.name);
    return files.map((f) => file('up-${f.name}')).toList();
  }

  @override
  Future<FolderEntity> createFolder(String folderName,
      {List<String>? fileIds}) async {
    await _step('createFolder', folderName);
    return folder('new');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

void main() {
  late _Repo repo;
  late FilemanagerBloc bloc;
  late List<FilemanagerState> emitted;
  late StreamSubscription<FilemanagerState> sub;

  Future<void> settle() => pumpEventQueue();
  List<FilemanagerItem> items() => (bloc.state as FilemanagerLoaded).items;
  FileEntity f(String id) =>
      items().whereType<FileItem>().firstWhere((i) => i.file.id == id).file;
  List<String> errors() => emitted
      .whereType<FilemanagerErrorActionState>()
      .map((e) => e.message)
      .toList();

  setUp(() async {
    repo = _Repo()
      ..items = [
        FolderItem(folder('d1')),
        FileItem(file('f1')),
        FileItem(file('f2')),
        FileItem(file('f3', folderId: 'd1')),
      ];
    bloc = FilemanagerBloc(
      fetchFileUsecase: FetchFilesUsecase(repo),
      getRecentFileIdsUsecase: GetRecentFileIdsUsecase(repo),
      fetchUsersUsecase: FetchUsersUsecase(repo),
      toggleFavoritesUsecase: ToggleFavoritesUsecase(repo),
      toggleFolderFavoriteUsecase: ToggleFolderFavoriteUsecase(repo),
      uploadFilesUsecase: UploadFilesUsecase(repo),
      deleteFileUsecase: DeleteFileUsecase(repo),
      deleteFolderUsecase: DeleteFolderUsecase(repo),
      createFolderUsecase: CreateFolderUsecase(repo),
      moveFileToFolderUsecase: MoveFileToFolderUsecase(repo),
      moveFileToRootUsecase: MoveFileToRootUsecase(repo),
      logFileActivityUsecase: LogFileActivityUsecase(repo),
      addTagUsecase: AddTagUsecase(repo),
      deleteTagUsecase: DeleteTagUsecase(repo),
      addShareParticipantUsecase: AddShareParticipantUsecase(repo),
      updateSharePermissionUsecase: UpdateSharePermissionUsecase(repo),
      removeShareParticipantUsecase: RemoveShareParticipantUsecase(repo),
    );
    emitted = [];
    sub = bloc.stream.listen(emitted.add);
    bloc.add(FilemanagerLoadingEvent());
    await settle();
  });

  tearDown(() async {
    await sub.cancel();
    await bloc.close();
  });

  test('load still succeeds when recent ids fail', () async {
    repo.recentFails = true;
    bloc.add(FilemanagerLoadingEvent());
    await settle();
    expect(bloc.state, isA<FilemanagerLoaded>());
    expect((bloc.state as FilemanagerLoaded).recentFileIds, isEmpty);
  });

  group('delete selected', () {
    test('does not call deleteFile for files inside a deleted folder',
        () async {
      bloc.add(const DeleteSelectedEvent(
          fileIds: ['f1', 'f3'], folderIds: ['d1']));
      await settle();
      expect(repo.calls, ['deleteFile:f1', 'deleteFolder:d1']);
      expect(items().map((i) => i.id), ['f2']);
      expect(
          emitted.whereType<FilemanagerSuccessActionState>().single.message,
          'Deleted 1 file and 1 folder');
    });

    test('partial failure keeps successfully deleted files removed', () async {
      repo.failIds.add('f2');
      bloc.add(const DeleteSelectedEvent(fileIds: ['f1', 'f2'], folderIds: []));
      await settle();
      expect(errors(), ['Failed to delete selected']);
      expect(items().map((i) => i.id), isNot(contains('f1')));
      expect(items().map((i) => i.id), contains('f2'));
    });
  });

  test('move to folder partial failure keeps moved files moved', () async {
    repo.failIds.add('f2');
    bloc.add(const MoveFileToFolderEvent(['f1', 'f2'], 'd1'));
    await settle();
    expect(errors(), ['Failed to move file to folder']);
    expect(f('f1').folderId, 'd1');
    expect(f('f2').folderId, isNull);
  });

  test('move to root clears folderId, failure restores it', () async {
    bloc.add(const MoveFileToRootEvent('f3'));
    await settle();
    expect(f('f3').folderId, isNull);

    repo.items = [FileItem(file('f3', folderId: 'd1'))];
    bloc.add(FilemanagerLoadingEvent());
    await settle();
    repo.failIds.add('f3');
    bloc.add(const MoveFileToRootEvent('f3'));
    await settle();
    expect(f('f3').folderId, 'd1');
  });

  test('slow upload does not undo a favorite toggled meanwhile', () async {
    repo.hold('upload');
    bloc.add(const UploadFilesEvent([PickedFile(name: 'x', size: 1)]));
    await settle();
    bloc.add(const ToggleFavoriteEvent('f1'));
    await settle();
    repo.release('upload');
    await settle();
    expect(f('f1').isFavorite, isTrue);
    expect(items().map((i) => i.id), contains('up-x'));
  });

  test('failed favorite only rolls back that file', () async {
    repo.hold('fav');
    repo.failIds.add('f1');
    bloc.add(const ToggleFavoriteEvent('f1'));
    await settle();
    bloc.add(const MoveFileToRootEvent('f3'));
    await settle();
    repo.release('fav');
    await settle();
    expect(f('f1').isFavorite, isFalse);
    expect(f('f3').folderId, isNull, reason: 'unrelated change must survive');
  });

  test('create folder moves selected files into it', () async {
    bloc.add(const CreateFolderEvent('Docs', fileIds: ['f1']));
    await settle();
    expect(f('f1').folderId, 'new');
    expect(items().last, isA<FolderItem>());
  });

  test('add tag ignores duplicates; failed delete tag restores it', () async {
    bloc.add(const AddTagEvent('f1', 'hr'));
    bloc.add(const AddTagEvent('f1', 'hr'));
    await settle();
    expect(f('f1').tagNames, ['hr']);

    repo.failIds.add('f1');
    bloc.add(const DeleteTagEvent('f1', 'hr'));
    await settle();
    expect(f('f1').tagNames, ['hr']);
  });

  test('share participants: no duplicates, failed remove restores', () async {
    const u = SharedUser(id: 'u1', name: 'U');
    bloc.add(const AddShareParticipantEvent('f1', u));
    await settle();
    bloc.add(const AddShareParticipantEvent('f1', u));
    await settle();
    expect(f('f1').sharedWith, hasLength(1));

    repo.failIds.add('f1');
    bloc.add(const RemoveShareParticipantEvent('f1', 'u1'));
    await settle();
    expect(f('f1').sharedWith, hasLength(1));
    expect(errors(), contains('Failed to remove share participant'));
  });
}
