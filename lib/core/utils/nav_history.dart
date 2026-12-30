/// Tracks in-app navigation history so the Android system Back button walks
/// back one screen at a time, reaches the Home dashboard (`/`), and only then
/// exits the application.
class BackNavigationStack {
  BackNavigationStack([List<String>? initial])
      : _stack = List<String>.from(initial ?? const ['/']);

  final List<String> _stack;

  static const Set<String> _moreChildren = {
    '/chat',
    '/alerts',
    '/resources',
    '/hostels',
    '/colonies',
    '/members',
    '/assistant',
    '/guidelines',
    '/feedback',
  };

  List<String> get history => List.unmodifiable(_stack);

  void recordVisit(String path) {
    final clean = path.isEmpty ? '/' : path;
    if (_stack.isNotEmpty && _stack.last == clean) return;
    if (clean == '/') {
      _stack
        ..clear()
        ..add('/');
      return;
    }
    // Avoid infinite loops when bouncing between two tabs: pop back if already immediately prior
    if (_stack.length >= 2 && _stack[_stack.length - 2] == clean) {
      _stack.removeLast();
      return;
    }
    _stack.add(clean);
    if (_stack.length > 30) {
      _stack.removeRange(1, _stack.length - 29);
    }
  }

  /// Returns the previous route to navigate to, or `null` if already on the
  /// Home dashboard (`/`) and the app should close.
  String? popTarget(String currentPath) {
    if (currentPath == '/') return null;

    if (_stack.length > 1) {
      _stack.removeLast();
      final prev = _stack.last;
      if (prev != currentPath) return prev;
    }

    if (_moreChildren.contains(currentPath)) {
      _stack
        ..clear()
        ..add('/')
        ..add('/more');
      return '/more';
    }

    _stack
      ..clear()
      ..add('/');
    return '/';
  }
}

