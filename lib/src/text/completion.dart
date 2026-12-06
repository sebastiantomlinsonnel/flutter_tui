/// What a text field can offer to type while you write: a [Suggestion],
/// and a [Completion] that holds the suggestions for one place.
library;

/// Something that can be typed.
class Suggestion {
  /// What is put in the text.
  final String text;

  /// What it means, shown next to it.
  final String help;

  /// Creates a suggestion.
  const Suggestion(this.text, [this.help = '']);
}

/// What can be typed at one place, and where the word being typed starts.
class Completion {
  /// The column the typed word starts at; accepting a suggestion replaces
  /// the text from here to the cursor.
  final int start;

  /// What can be typed, the best first.
  final List<Suggestion> suggestions;

  /// Creates a completion.
  const Completion(this.start, this.suggestions);
}
