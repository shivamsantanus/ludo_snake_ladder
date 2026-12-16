import 'package:flutter/material.dart';

/// How well a bot seat plays (F4). Only Ludo has a choice to make (which
/// token to move), so only Ludo bots differ; see `chooseLudoToken`.
enum BotLevel {
  /// Mostly moves a token at random: misses captures, walks into danger.
  easy,

  /// The fixed priority ladder: capture, release, safe cell or home, advance.
  normal,

  /// Weighs every move: also keeps out of reach of opponents, runs from
  /// danger and takes the token that gains most.
  hard;

  String get label => switch (this) {
        BotLevel.easy => 'Easy',
        BotLevel.normal => 'Normal',
        BotLevel.hard => 'Hard',
      };

  /// The level saved as [name]; anything unknown (or absent) is [normal].
  static BotLevel fromName(Object? name) => BotLevel.values.firstWhere(
        (l) => l.name == name,
        orElse: () => BotLevel.normal,
      );
}

class Player {
  final String id;
  final String name;
  final Color color;

  /// When true this seat is played by the computer: it rolls and (in Ludo)
  /// picks a token automatically, promptly, without waiting for a human tap.
  /// See `chooseLudoToken` for the move strategy and the game screens for the
  /// short bot roll delay.
  final bool isBot;

  /// How well this seat plays when it [isBot] (F4). Ignored for a human.
  final BotLevel botLevel;

  const Player({
    required this.id,
    required this.name,
    required this.color,
    this.isBot = false,
    this.botLevel = BotLevel.normal,
  });

  Player copyWith({
    String? name,
    Color? color,
    bool? isBot,
    BotLevel? botLevel,
  }) =>
      Player(
        id: id,
        name: name ?? this.name,
        color: color ?? this.color,
        isBot: isBot ?? this.isBot,
        botLevel: botLevel ?? this.botLevel,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'color': color.toARGB32(),
        'isBot': isBot,
        'botLevel': botLevel.name,
      };

  factory Player.fromJson(Map<String, dynamic> json) => Player(
        id: json['id'] as String,
        name: json['name'] as String,
        color: Color(json['color'] as int),
        // Absent in saves from before bots existed → default to a human seat.
        isBot: json['isBot'] as bool? ?? false,
        // Absent in saves from before F4 → the bot those saves had.
        botLevel: BotLevel.fromName(json['botLevel']),
      );
}
