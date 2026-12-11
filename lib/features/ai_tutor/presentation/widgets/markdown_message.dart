import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:markdown/markdown.dart' as md;

/// Renders Markdown + inline/block LaTeX.
/// Taken from the original File 1 implementation — behaviour unchanged.
class MarkdownMessage extends StatelessWidget {
  const MarkdownMessage({
    super.key,
    required this.data,
    required this.isUser,
  });

  final String data;
  final bool   isUser;

  static final _blockLatex = RegExp(r'\$\$([\s\S]*?)\$\$');

  @override
  Widget build(BuildContext context) {
    final widgets = <Widget>[];
    int last = 0;

    for (final m in _blockLatex.allMatches(data)) {
      if (m.start > last) {
        widgets.add(_markdownWidget(data.substring(last, m.start)));
      }
      widgets.add(_blockMath(m.group(1)!.trim()));
      last = m.end;
    }
    if (last < data.length) {
      widgets.add(_markdownWidget(data.substring(last)));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  Widget _blockMath(String latex) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Center(
          child: Math.tex(
            latex,
            textStyle: TextStyle(
              color:    isUser ? Colors.white : const Color(0xFFe2e8f0),
              fontSize: 16,
            ),
            onErrorFallback: (_) => Text(
              '\$\$$latex\$\$',
              style: const TextStyle(
                  color: Color(0xFFfbbf24),
                  fontSize: 13,
                  fontFamily: 'monospace'),
            ),
          ),
        ),
      );

  Widget _markdownWidget(String text) {
    final textColor =
        isUser ? Colors.white : Colors.white.withValues(alpha: 0.9);

    return MarkdownBody(
      data:          text,
      selectable:    true,
      inlineSyntaxes: [_InlineLatexSyntax()],
      builders:      {'latex': _InlineLatexBuilder(isUser: isUser)},
      styleSheet: MarkdownStyleSheet(
        p:      TextStyle(color: textColor, fontSize: 14, height: 1.55),
        h1:     const TextStyle(
            color: Color(0xFF818cf8), fontSize: 18, fontWeight: FontWeight.w700),
        h2:     const TextStyle(
            color: Color(0xFF818cf8), fontSize: 16, fontWeight: FontWeight.w700),
        h3:     const TextStyle(
            color: Color(0xFF818cf8), fontSize: 15, fontWeight: FontWeight.w700),
        strong: TextStyle(
            color: isUser ? Colors.white : const Color(0xFFe2e8f0),
            fontWeight: FontWeight.w700),
        em: TextStyle(color: textColor, fontStyle: FontStyle.italic),
        code: const TextStyle(
            color:           Color(0xFF7dd3fc),
            backgroundColor: Color(0xFF0f172a),
            fontSize:        13,
            fontFamily:      'monospace'),
        codeblockDecoration: BoxDecoration(
          color:        const Color(0xFF0f172a),
          borderRadius: BorderRadius.circular(8),
          border:       Border.all(color: const Color(0xFF334155)),
        ),
        blockquoteDecoration: const BoxDecoration(
          color:  Color(0x116366f1),
          border: Border(
              left: BorderSide(color: Color(0xFF6366f1), width: 3)),
        ),
        listBullet: TextStyle(
            color: isUser ? Colors.white70 : const Color(0xFF818cf8)),
        horizontalRuleDecoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xFF334155))),
        ),
      ),
    );
  }
}

// ── Inline LaTeX syntax ───────────────────────────────────────────

class _InlineLatexSyntax extends md.InlineSyntax {
  _InlineLatexSyntax() : super(r'\$([^\$\n]+?)\$');

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Element.text('latex', match.group(1)!));
    return true;
  }
}

class _InlineLatexBuilder extends MarkdownElementBuilder {
  _InlineLatexBuilder({required this.isUser});
  final bool isUser;

  @override
  Widget? visitElementAfter(
      md.Element element, TextStyle? preferredStyle) {
    return Math.tex(
      element.textContent,
      textStyle: TextStyle(
        color:    isUser ? Colors.white : const Color(0xFFe2e8f0),
        fontSize: 14,
      ),
      onErrorFallback: (_) => Text(
        '\$${element.textContent}\$',
        style: const TextStyle(
            color:      Color(0xFFfbbf24),
            fontSize:   13,
            fontFamily: 'monospace'),
      ),
    );
  }
}
