import 'dart:convert';

import 'package:flutter/material.dart';

class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.avatarUrl,
    this.iconSize = 24,
  });

  final String? avatarUrl;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final value = avatarUrl;
    if (value == null || value.isEmpty) return _placeholder(context);

    const dataUrlPrefix = 'data:image/jpeg;base64,';
    if (value.startsWith(dataUrlPrefix)) {
      try {
        return Image.memory(
          base64Decode(value.substring(dataUrlPrefix.length)),
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _placeholder(context),
        );
      } on FormatException {
        return _placeholder(context);
      }
    }

    return Image.network(
      value,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => _placeholder(context),
    );
  }

  Widget _placeholder(BuildContext context) => Icon(
        Icons.person_rounded,
        color: Theme.of(context).colorScheme.primary,
        size: iconSize,
      );
}
