import 'package:employeeos/view/filemanager/domain/index.dart';

String formatUserPermission(UserPermission permission) {
  switch (permission) {
    case UserPermission.view:
      return 'View';
    case UserPermission.edit:
      return 'Edit';
  }
}
