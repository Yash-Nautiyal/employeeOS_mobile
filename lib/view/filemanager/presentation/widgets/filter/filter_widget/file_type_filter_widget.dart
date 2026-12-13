import 'package:flutter/material.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/filemanager/presentation/index.dart';

class FilterFileTypeWidget extends StatelessWidget {
  final ThemeData theme;

  const FilterFileTypeWidget({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    final controller = FilterControllerProvider.of(context);
    final selectedTypes = controller.filterState.fileTypeFilter.selectedTypes;
    final isActive = controller.filterState.fileTypeFilter.isActive;
    final isMobile = MediaQuery.sizeOf(context).width < 600;

    return ResponsivePopup(
      position: isMobile ? PopupPosition.top : PopupPosition.left,
      width: 300,
      anchorBuilder: (context, popup) => GestureDetector(
        onTap: popup.toggle,
        child: FileTypeFilterTrigger(
          selectedTypes: selectedTypes,
          isActive: isActive,
          theme: theme,
        ),
      ),
      builder: (context) => ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 250),
        child: FileTypeFilterContent(
          popupController: ResponsivePopup.maybeOf(context)!,
          selectedTypes: selectedTypes,
          theme: theme,
          controller: controller,
        ),
      ),
    );
  }
}
