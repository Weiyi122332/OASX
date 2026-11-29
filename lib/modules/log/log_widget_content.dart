part of 'log_widget.dart';

class LogContent extends StatelessWidget {
  const LogContent({
    super.key,
    required this.controller,
    required this.scrollController,
    required this.onUserScroll,
  });

  final LogMixin controller;
  final ScrollController scrollController;
  final Function() onUserScroll;

  @override
  Widget build(BuildContext context) {
    final tokens = context.oasTokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return OasCard(
      margin: const EdgeInsets.fromLTRB(0, 0, 0, 10),
      backgroundColor: tokens.canvasBackground,
      padding: const EdgeInsets.all(10),
      child: NotificationListener<UserScrollNotification>(
        onNotification: (notification) {
          onUserScroll();
          return false;
        },
        child: Obx(
          () => ListView.builder(
            controller: scrollController,
            itemCount: controller.logs.length,
            itemBuilder: (context, index) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 1),
              child: EasyRichText(
                controller.logs[index],
                patternList: _buildPatterns(isDark: isDark),
                selectable: true,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                defaultStyle: _selectStyle(context),
              ),
            ),
          ),
        ),
      ),
    ).constrained(width: double.infinity, height: double.infinity);
  }

  List<EasyRichTextPattern> _buildPatterns({required bool isDark}) {
    return [
      const EasyRichTextPattern(
        targetString: 'INFO',
        style: TextStyle(
          color: Color.fromARGB(255, 55, 109, 136),
          fontFeatures: [FontFeature.tabularFigures()],
        ),
        suffixInlineSpan: TextSpan(
          style: TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
          text: '      ',
        ),
      ),
      EasyRichTextPattern(
        targetString: 'WARNING',
        style: TextStyle(
          color: isDark ? const Color(0xfffbbf24) : const Color(0xffd97706),
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      const EasyRichTextPattern(
        targetString: 'ERROR',
        style: TextStyle(
          color: Colors.red,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
        suffixInlineSpan: TextSpan(
          style: TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
          text: '    ',
        ),
      ),
      const EasyRichTextPattern(
        targetString: 'CRITICAL',
        style: TextStyle(
          color: Colors.red,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
        suffixInlineSpan: TextSpan(text: '   '),
      ),
      const EasyRichTextPattern(
        targetString: r'(\d{2}:\d{2}:\d{2}\.\d{3})',
        style: TextStyle(
          color: Colors.cyan,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
      const EasyRichTextPattern(
        targetString: r'[\{\[\(\)\]\}]',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      const EasyRichTextPattern(
        targetString: 'True',
        style: TextStyle(color: Colors.lightGreen),
      ),
      const EasyRichTextPattern(
        targetString: 'False',
        style: TextStyle(color: Colors.red),
      ),
      const EasyRichTextPattern(
        targetString: 'None',
        style: TextStyle(color: Colors.purple),
      ),
      const EasyRichTextPattern(
        targetString: r'(某喵*某喵)|(~~*~~)',
        style: TextStyle(color: Colors.lightGreen),
      ),
    ];
  }

  TextStyle _selectStyle(BuildContext context) {
    return context.mediaQuery.orientation == Orientation.portrait
        ? Theme.of(context).textTheme.bodySmall!
        : Theme.of(context).textTheme.titleSmall!;
  }
}
