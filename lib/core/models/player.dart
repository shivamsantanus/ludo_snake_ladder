import 'package:flutter/material.dart';

class Player {
  final String id;
  final String name;
  final Color color;

  /// When true this seat is played by the computer: it rolls and (in Ludo)
  /// picks a token automatically, promptly, without waiting for a human tap.
  /// See `chooseLudoToken` for the move strategy and the game screens for the
  /// short bot roll delay.
  final bool isBot;

  const Player({
    required this.id,
    required this.name,
    required this.color,
    this.isBot = false,
  });

  Player copyWith({String? name, Color? color, bool? isBot}) => Player(
        id: id,
        name: name ?? this.name,
        color: color ?? this.color,
        isBot: isBot ?? this.isBot,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'color': color.toARGB32(),
        'isBot': isBot,
      };

  factory Player.fromJson(Map<String, dynamic> json) => Player(
        id: json['id'] as String,
        name: json['name'] as String,
        color: Color(json['color'] as int),
        // Absent in saves from before bots existed → default to a human seat.
        isBot: json['isBot'] as bool? ?? false,
      );
}
