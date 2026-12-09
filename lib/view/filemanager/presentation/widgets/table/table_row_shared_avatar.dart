import 'package:flutter/material.dart';
import 'package:employeeos/core/index.dart';

import 'package:employeeos/view/filemanager/domain/index.dart';

class SharedUsersTooltip extends StatefulWidget {
  const SharedUsersTooltip({
    super.key,
    required this.users,
    required this.child,
    this.stackHeight = 40,
    this.avatarSize = 20,
  });

  final List<SharedUser> users; // expects fields: avatarUrl, name, email
  final Widget child; // your AnimatedAvatarStack
  final double stackHeight;
  final double avatarSize;

  @override
  State<SharedUsersTooltip> createState() => _SharedUsersTooltipState();
}

class _SharedUsersTooltipState extends State<SharedUsersTooltip> {
  @override
  Widget build(BuildContext context) {
    return ResponsivePopup(
      position: PopupPosition.left,
      width: 250,
      maxHeight: 280,
      anchorBuilder: (context, popup) => InkWell(
        onTap: popup.toggle,
        borderRadius: BorderRadius.circular(widget.avatarSize),
        child: SizedBox(height: widget.stackHeight, child: widget.child),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.tight),
        child: _SharedUsersList(
            users: widget.users, avatarSize: widget.avatarSize),
      ),
    );
  }
}

class _SharedUsersList extends StatelessWidget {
  const _SharedUsersList({required this.users, required this.avatarSize});
  final List<SharedUser> users;
  final double avatarSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView.separated(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      itemCount: users.length,
      separatorBuilder: (_, __) => Padding(
        padding: const EdgeInsets.only(left: 50.0),
        child: Divider(
          height: 1,
          thickness: 0.6,
          color: theme.dividerColor,
        ),
      ),
      itemBuilder: (context, i) {
        final u = users[i];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              _AvatarCircle(size: avatarSize, url: u.avatarUrl, name: u.name),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      u.name,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.tertiary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      u.email,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.disabledColor),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AvatarCircle extends StatelessWidget {
  const _AvatarCircle(
      {required this.size, required this.url, required this.name});
  final double size;
  final String? url;
  final String name;

  @override
  Widget build(BuildContext context) {
    final initials = _initials(name);
    return ClipOval(
      child: (url != null && url!.isNotEmpty)
          ? CircleAvatar(
              backgroundImage: NetworkImage(url!),
              radius: size,
            )
          : CircleAvatar(
              child: Text(
                initials,
                style: TextStyle(
                  fontSize: size * 0.42,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
    );
  }

  String _initials(String n) {
    final parts = n.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '?';
    if (parts.length == 1)
      return parts.first.characters.take(2).toString().toUpperCase();
    return (parts.first.characters.first + parts.last.characters.first)
        .toUpperCase();
  }
}
