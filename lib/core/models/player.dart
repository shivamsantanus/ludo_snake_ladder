import 'package:flutter/material.dart';

class Player {
  final String id;
  final String name;
  final Color color;

  const Player({required this.id, required this.name, required this.color});

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'color': color.toARGB32(),
      };

  factory Player.fromJson(Map<String, dynamic> json) => Player(
        id: json['id'] as String,
        name: json['name'] as String,
        color: Color(json['color'] as int),
      );
}
