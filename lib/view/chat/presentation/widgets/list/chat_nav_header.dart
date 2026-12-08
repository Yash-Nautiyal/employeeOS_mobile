import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:toastification/toastification.dart';

import 'package:employeeos/core/index.dart';

class ChatNavHeader extends StatelessWidget implements PreferredSizeWidget {
  final ThemeData theme;
  final VoidCallback toggleSearch;
  final VoidCallback closeAllFields;
  final bool isSearchExpanded;
  final String currentUserId;
  final TextEditingController controller;
  final VoidCallback onNewChat;

  /// 0 to 1 as the list scrolls; shrinks the title from large to bar size.
  final ValueListenable<double>? collapse;

  @override
  Size get preferredSize => const Size.fromHeight(55);

  const ChatNavHeader({
    super.key,
    required this.theme,
    required this.toggleSearch,
    required this.isSearchExpanded,
    required this.closeAllFields,
    required this.currentUserId,
    required this.controller,
    required this.onNewChat,
    this.collapse,
  });

  @override
  Widget build(BuildContext context) {
    final GlobalKey popupAnchorKey = GlobalKey();
    final LayerLink layerLink = LayerLink();
    final ResponsivePopupController popupController =
        ResponsivePopupController();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.page, 0, AppSpacing.page, AppSpacing.inline),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              ValueListenableBuilder<double>(
                valueListenable: collapse ?? const AlwaysStoppedAnimation(0),
                builder: (context, t, _) => Text(
                  'Chat',
                  style: TextStyle.lerp(theme.textTheme.displaySmall,
                      theme.textTheme.titleLarge, t),
                ),
              ),
              Flexible(
                child: Row(
                  children: [
                    // badges.Badge(
                    //   badgeContent: CircleAvatar(
                    //     radius: 6.7,
                    //     backgroundColor: theme.scaffoldBackgroundColor,
                    //     child: const CircleAvatar(
                    //       radius: 5,
                    //       backgroundColor: AppPallete.successMain,
                    //     ),
                    //   ),
                    //   badgeStyle:
                    //       const badges.BadgeStyle(badgeColor: Colors.transparent),
                    //   position: badges.BadgePosition.bottomEnd(end: -7, bottom: -2),
                    //   child: const CircleAvatar(
                    //     radius: 23,
                    //   ),
                    // ),
                    const Spacer(),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      transitionBuilder:
                          (Widget child, Animation<double> animation) {
                        return FadeTransition(
                          opacity: animation,
                          child: SizeTransition(
                            sizeFactor: animation,
                            axis: Axis.horizontal,
                            child: child,
                          ),
                        );
                      },
                      child: isSearchExpanded
                          ? Container(
                              key: const ValueKey('search-field'),
                              height:
                                  55, // <-- Increase height to fit floating label
                              alignment: Alignment.center,
                              child: _buildSearchField(),
                            )
                          : GestureDetector(
                              onTap: toggleSearch.call,
                              // Plain like the add button next to it, and as
                              // tall as the field so opening it doesn't push
                              // the list down.
                              child: Container(
                                key: const ValueKey('search-icon'),
                                height: 55,
                                padding:
                                    const EdgeInsets.all(AppSpacing.inline),
                                child: SvgPicture.asset(
                                  'assets/icons/ic-eva_search-fill.svg',
                                  width: 24,
                                  colorFilter: ColorFilter.mode(
                                      theme.disabledColor, BlendMode.srcIn),
                                ),
                              ),
                            ),
                    ),
                    Popup(
                      layerLink: layerLink,
                      popupAnchorKey: popupAnchorKey,
                      popupController: popupController,
                      manualOffset: const Offset(-5, 0),
                      arrowOffset: .9,
                      arrowColor: theme.brightness == Brightness.dark
                          ? AppPallete.darkBackgroundGradient.colors[3]
                          : AppPallete.lightBackgroundGradient.colors[3],
                      icon: SvgPicture.asset(
                        'assets/icons/common/solid/ic-mingcute_add-line.svg',
                        colorFilter: ColorFilter.mode(
                            theme.disabledColor, BlendMode.srcIn),
                      ),
                      items: [
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.tight),
                          child: ResponsivePopupItem(
                              svgIcon:
                                  "assets/icons/common/solid/ic-solar_user-plus-bold.svg",
                              title: 'New Chat',
                              onTap: onNewChat),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.tight),
                          child: ResponsivePopupItem(
                              svgIcon:
                                  'assets/icons/common/solid/ic-mingcute-group-3-fill.svg',
                              title: 'New Group',
                              onTap: () {
                                // TODO: Implement new group functionality
                                showCustomToast(
                                  context: context,
                                  title: 'Info',
                                  description:
                                      'Feature not available for demo!',
                                  type: ToastificationType.info,
                                );
                              }),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return Container(
      key: const ValueKey('search-field'),
      constraints: const BoxConstraints(maxWidth: 210),
      child: CustomTextfield(
        controller: controller,
        keyboardType: TextInputType.text,
        theme: theme,
        fontSize: 17,
        isSearchField: true,
        onchange: (_) {},
        hintText: "Search Conversation",
        close: true,
        onClose: () => closeAllFields.call(),
      ),
    );
  }
}
