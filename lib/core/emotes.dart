/// The quick emotes a player can send in an online match (F5): six emoji
/// and four short phrases (the user's "mixed" set). [id] is the wire form,
/// which `database.rules.json` lists too, so add any new one there as well.
enum Emote {
  thumbsUp('thumbs', '👍'),
  laugh('laugh', '😂'),
  wow('wow', '😮'),
  cry('cry', '😭'),
  angry('angry', '😠'),
  party('party', '🎉'),
  niceMove('nice', 'Nice move!', phrase: true),
  lucky('lucky', 'Lucky!', phrase: true),
  hurry('hurry', 'Hurry up!', phrase: true),
  goodGame('gg', 'Good game', phrase: true);

  final String id;

  /// What is shown: one emoji, or a phrase.
  final String text;
  final bool phrase;

  const Emote(this.id, this.text, {this.phrase = false});

  /// Null for an id this build doesn't know (a newer app sent it).
  static Emote? byId(String id) {
    for (final e in values) {
      if (e.id == id) return e;
    }
    return null;
  }
}
