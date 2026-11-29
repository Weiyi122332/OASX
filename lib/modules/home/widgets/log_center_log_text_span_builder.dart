part of 'log_center_panel.dart';

/// Builds highlighted spans for one log line without selectable text overhead.
class _LogTextSpanBuilder {
  /// Creates one span builder.
  const _LogTextSpanBuilder(
    this.source,
    this.baseStyle,
    this.colors,
    this.tokens,
  );

  final ColorScheme colors;
  final OasDesignTokens tokens;

  /// Raw log text.
  final String source;

  /// Base style inherited by all generated spans.
  final TextStyle baseStyle;

  /// Builds a compact set of spans for common log tokens.
  List<InlineSpan> build() {
    final value = _trimTrailingBreaks(source);
    final spans = <InlineSpan>[];
    var plainStart = 0;
    var index = 0;
    while (index < value.length) {
      final token = _matchToken(value, index);
      if (token == null) {
        index++;
        continue;
      }
      if (plainStart < index) {
        spans.add(TextSpan(text: value.substring(plainStart, index)));
      }
      spans.add(token);
      index += token.toPlainText().length;
      plainStart = index;
    }
    if (plainStart < value.length) {
      spans.add(TextSpan(text: value.substring(plainStart)));
    }
    return spans.isEmpty ? [TextSpan(text: value)] : spans;
  }

  /// Finds one token match at the current index.
  TextSpan? _matchToken(String value, int index) {
    final timestampLength = _timestampLength(value, index);
    if (timestampLength > 0) {
      final tsColor = colors.brightness == Brightness.dark
          ? const Color(0xff67e8f9)
          : const Color(0xff0f766e);
      return TextSpan(
        text: value.substring(index, index + timestampLength),
        style: baseStyle.copyWith(color: tsColor),
      );
    }
    for (final token in _tokens) {
      if (_matchesToken(value, index, token)) {
        final (color, bold) = switch (token) {
          'CRITICAL' || 'ERROR' => (tokens.errorColor, true),
          'False' => (tokens.errorColor, false),
          'WARNING' => (tokens.warningColor, true),
          'INFO' => (tokens.infoColor, true),
          'True' => (tokens.runningColor, false),
          'None' => (colors.secondary, false),
          _ => (colors.tertiary, false),
        };
        return TextSpan(
          text: token,
          style: baseStyle.copyWith(
            color: color,
            fontWeight: bold ? FontWeight.w700 : null,
          ),
        );
      }
    }
    return null;
  }

  /// Returns the matched timestamp length at the current index.
  int _timestampLength(String value, int index) {
    const fullLength = 23;
    const shortDateLength = 18;
    const timeLength = 12;
    if (_matchesTimestamp(value, index, fullLength, dateWidth: 4)) {
      return fullLength;
    }
    if (_matchesTimestamp(value, index, shortDateLength, dateWidth: 2)) {
      return shortDateLength;
    }
    if (_matchesTimestamp(value, index, timeLength, dateWidth: 0)) {
      return timeLength;
    }
    return 0;
  }

  /// Checks one timestamp pattern without allocating a regular expression.
  bool _matchesTimestamp(
    String value,
    int index,
    int length, {
    required int dateWidth,
  }) {
    if (index + length > value.length) {
      return false;
    }
    if (dateWidth == 0) {
      return _isTime(value, index);
    }
    if (dateWidth == 2) {
      return _isDigitRange(value, index, 2) &&
          value[index + 2] == '-' &&
          _isDigitRange(value, index + 3, 2) &&
          value[index + 5] == ' ' &&
          _isTime(value, index + 6);
    }
    return _isDigitRange(value, index, 4) &&
        value[index + 4] == '-' &&
        _isDigitRange(value, index + 5, 2) &&
        value[index + 7] == '-' &&
        _isDigitRange(value, index + 8, 2) &&
        value[index + 10] == ' ' &&
        _isTime(value, index + 11);
  }

  /// Checks one HH:mm:ss.SSS timestamp portion.
  bool _isTime(String value, int index) {
    return _isDigitRange(value, index, 2) &&
        value[index + 2] == ':' &&
        _isDigitRange(value, index + 3, 2) &&
        value[index + 5] == ':' &&
        _isDigitRange(value, index + 6, 2) &&
        value[index + 8] == '.' &&
        _isDigitRange(value, index + 9, 3);
  }

  /// Checks whether a token starts at the current word boundary.
  bool _matchesToken(String value, int index, String token) {
    if (!value.startsWith(token, index)) {
      return false;
    }
    final before = index == 0 ? 32 : value.codeUnitAt(index - 1);
    final afterIndex = index + token.length;
    final after = afterIndex >= value.length
        ? 32
        : value.codeUnitAt(afterIndex);
    return !_isWordCode(before) && !_isWordCode(after);
  }

  /// Checks whether a range contains only digits.
  bool _isDigitRange(String value, int start, int length) {
    for (var offset = 0; offset < length; offset++) {
      final code = value.codeUnitAt(start + offset);
      if (code < 48 || code > 57) {
        return false;
      }
    }
    return true;
  }

  /// Checks whether one code unit is part of an identifier-like word.
  bool _isWordCode(int code) {
    return (code >= 48 && code <= 57) ||
        (code >= 65 && code <= 90) ||
        (code >= 97 && code <= 122) ||
        code == 95;
  }

  /// Removes trailing line breaks without allocating a regular expression.
  String _trimTrailingBreaks(String value) {
    var end = value.length;
    while (end > 0) {
      final codeUnit = value.codeUnitAt(end - 1);
      if (codeUnit != 10 && codeUnit != 13) {
        break;
      }
      end--;
    }
    return end == value.length ? value : value.substring(0, end);
  }

  /// Static token list used for bounded highlighting.
  static const _tokens = [
    'CRITICAL',
    'WARNING',
    'ERROR',
    'INFO',
    'True',
    'False',
    'None',
  ];
}
