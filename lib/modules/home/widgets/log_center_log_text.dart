part of 'log_center_panel.dart';

/// Shared lightweight rich log text renderer.
class LogCenterLogText extends StatelessWidget {
  /// Creates one log text row.
  const LogCenterLogText({
    super.key,
    required this.line,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
    this.softWrap = false,
  });

  /// Raw log text.
  final String line;

  /// Maximum visible lines.
  final int? maxLines;

  /// Overflow behavior for the rendered line.
  final TextOverflow overflow;

  /// Whether the text can wrap.
  final bool softWrap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.oasTokens;
    final style = _selectStyle(context);
    final richText = line.length <= kErrorLogPlainTextThreshold;
    final selectionStyle = DefaultSelectionStyle.of(context);
    final isBanner = _isBannerLine(line);
    final content = RichText(
      text: TextSpan(
        style: style,
        children: richText
            ? _LogTextSpanBuilder(
                line,
                style,
                Theme.of(context).colorScheme,
                tokens,
              ).build()
            : [TextSpan(text: line)],
      ),
      selectionRegistrar: SelectionContainer.maybeOf(context),
      selectionColor:
          selectionStyle.selectionColor ??
          Theme.of(context).colorScheme.primary.withValues(alpha: 0.28),
      maxLines: maxLines,
      overflow: overflow,
      softWrap: softWrap,
      textScaler: MediaQuery.textScalerOf(context),
    );

    if (isBanner) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: tokens.softAccent.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(tokens.controlRadius - 3),
        ),
        child: content,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      child: content,
    );
  }

  bool _isBannerLine(String text) {
    var body = text.trim();
    final firstBar = body.indexOf(' | ');
    if (firstBar >= 0) {
      final secondBar = body.indexOf(' | ', firstBar + 3);
      if (secondBar >= 0) {
        body = body.substring(secondBar + 3).trim();
      } else {
        body = body.substring(firstBar + 3).trim();
      }
    }
    if (body.length < 6) {
      return false;
    }
    return (body.startsWith('<<< ') && body.endsWith(' >>>')) ||
        (body.startsWith('===') && body.endsWith('===')) ||
        (body.startsWith('---') && body.endsWith('---'));
  }

  /// Selects the monospace-friendly log text style.
  TextStyle _selectStyle(BuildContext context) {
    return Theme.of(context).textTheme.bodySmall!.copyWith(
      fontSize: 12.2,
      fontFamilyFallback: const [
        'JetBrains Mono',
        'Cascadia Mono',
        'Consolas',
        'monospace',
      ],
      fontFeatures: const [FontFeature.tabularFigures()],
      height: 1.48,
    );
  }
}
