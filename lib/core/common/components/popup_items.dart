import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';

import 'package:employeeos/core/index.dart';

/// The app's popup row: an icon or SVG icon, then the title. Built on the
/// package's [PopupItem], so a tap closes the popup it is in.
class ResponsivePopupItem extends StatelessWidget {
  final String title;
  final IconData? icon;
  final String? svgIcon;
  final VoidCallback onTap;
  final Color? color;

  const ResponsivePopupItem({
    super.key,
    required this.title,
    required this.onTap,
    this.icon,
    this.color,
    this.svgIcon,
  });

  @override
  Widget build(BuildContext context) {
    return PopupItem(
      title: title,
      color: color,
      onTap: onTap,
      gap: AppSpacing.inline,
      leading: _PopupIcon(icon: icon, svgIcon: svgIcon, color: color),
    );
  }
}

/// A row that shows whether it is the current choice.
class SelectivePopupItem extends StatelessWidget {
  final String title;
  final IconData? icon;
  final String? svgIcon;
  final VoidCallback onTap;
  final Color? color;
  final bool isSelected;
  const SelectivePopupItem({
    super.key,
    required this.title,
    required this.onTap,
    this.icon,
    this.color,
    this.svgIcon,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.tight),
      decoration: BoxDecoration(
        color: isSelected
            ? theme.dividerColor.withValues(alpha: .15)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.inline),
        child: ResponsivePopupItem(
          title: title,
          onTap: onTap,
          icon: icon,
          svgIcon: svgIcon,
          color: color,
        ),
      ),
    );
  }
}

/// A dashed divider, then a red delete row.
class DestructivePopupItem extends StatelessWidget {
  final VoidCallback onTap;
  final String title;
  final String svgIcon;
  final Color color;
  const DestructivePopupItem({
    super.key,
    required this.onTap,
    this.title = 'Delete',
    this.svgIcon =
        'assets/icons/common/solid/ic-solar_trash-bin-trash-bold.svg',
    this.color = Colors.red,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        const SizedBox(height: AppSpacing.inline),
        CustomDivider(
          color: theme.dividerColor.withAlpha(100),
          dashWidth: 2.3,
        ),
        const SizedBox(height: AppSpacing.inline),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.tight),
          child: ResponsivePopupItem(
            title: title,
            svgIcon: svgIcon,
            color: color,
            onTap: onTap,
          ),
        ),
      ],
    );
  }
}

class ViewPopupItem extends ResponsivePopupItem {
  const ViewPopupItem({
    super.key,
    super.title = 'View',
    required super.onTap,
    super.svgIcon = 'assets/icons/common/solid/ic-solar_eye-bold.svg',
    super.color,
  });
}

class EditPopupItem extends ResponsivePopupItem {
  const EditPopupItem({
    super.key,
    super.title = 'Edit',
    required super.onTap,
    super.svgIcon = 'assets/icons/common/solid/ic-solar_pen-bold.svg',
    super.color,
  });
}

class _PopupIcon extends StatelessWidget {
  const _PopupIcon({this.icon, this.svgIcon, this.color});

  final IconData? icon;
  final String? svgIcon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? Theme.of(context).colorScheme.tertiary;
    if (icon != null) {
      return Icon(icon, size: AppSizes.iconInText + 2, color: tint);
    }
    if (svgIcon != null) {
      return SvgPicture.asset(
        svgIcon!,
        width: AppSizes.icon,
        colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
      );
    }
    return const SizedBox.shrink();
  }
}
