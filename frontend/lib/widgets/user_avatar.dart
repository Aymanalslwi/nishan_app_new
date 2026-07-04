import 'dart:io';

import 'package:flutter/material.dart';
import '../models/user.dart';

class UserAvatar extends StatelessWidget {
  final double radius;
  final String? localPath;

  const UserAvatar({Key? key, this.radius = 24, this.localPath})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    // If a local file path is provided and exists, show it first (preview)
    if (localPath != null &&
        localPath!.isNotEmpty &&
        File(localPath!).existsSync()) {
      return CircleAvatar(
        radius: radius,
        backgroundImage: FileImage(File(localPath!)),
        backgroundColor: Theme.of(context).colorScheme.primary,
      );
    }

    // If server avatar URL is available, load from network with fallback
    final avatarUrl = User.current?.avatarUrl;
    if (avatarUrl != null && avatarUrl.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          avatarUrl,
          width: radius * 2,
          height: radius * 2,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return CircleAvatar(
              radius: radius,
              backgroundColor: Theme.of(context).colorScheme.primary,
              child: Icon(Icons.person, size: radius, color: Colors.white),
            );
          },
        ),
      );
    }

    // Fallback: simple placeholder with initial icon
    return CircleAvatar(
      radius: radius,
      backgroundColor: Theme.of(context).colorScheme.primary,
      child: Icon(Icons.person, size: radius, color: Colors.white),
    );
  }
}
