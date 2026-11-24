sealed class SearchEvent {
  const SearchEvent();
}

/// The user pressed "search" on the keyboard.
final class SearchSubmitted extends SearchEvent {
  const SearchSubmitted(this.query);

  final String query;
}

/// The user tapped the clear (×) button.
final class SearchCleared extends SearchEvent {
  const SearchCleared();
}
