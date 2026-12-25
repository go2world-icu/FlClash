import 'package:flutter/material.dart';
import 'package:prism_ui/prism_ui.dart' show AppShape;
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:prism_ui/shape.dart';

/// Markdown样式配置
/// 用于统一管理应用内Markdown内容的显示样式
class NoticeMarkdownStyles {
  /// 获取通知内容的Markdown样式
  ///
  /// 样式设计原则：
  /// - H1-H6: 降级处理，因为通知标题已在顶部显示
  /// - 正文: 适中的行高和字体大小，保持可读性
  /// - 链接: 使用主题色，支持点击
  /// - 代码: 等宽字体，有背景区分
  static MarkdownStyleSheet getNoticeContentStyle(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    TextStyle? heading(
      TextStyle? style, {
      double spacing = 0.15,
      FontWeight weight = FontWeight.bold,
    }) => style?.copyWith(
      fontWeight: weight,
      color: colorScheme.onSurface,
      height: 1.3,
      letterSpacing: spacing,
    );
    return MarkdownStyleSheet(
      p: textTheme.bodyMedium?.copyWith(
        color: colorScheme.onSurface,
        height: 1.6,
        letterSpacing: 0.15,
      ),

      h1: heading(textTheme.titleLarge),
      h2: heading(textTheme.titleMedium),
      h3: heading(textTheme.bodyLarge),
      h4: heading(textTheme.bodyMedium, spacing: 0.1),
      h5: heading(textTheme.bodyMedium, spacing: 0.1, weight: FontWeight.w600),
      h6: heading(textTheme.bodyMedium, spacing: 0.1, weight: FontWeight.w500),

      strong: textTheme.bodyMedium?.copyWith(
        fontWeight: FontWeight.bold,
        color: colorScheme.onSurface,
      ),

      em: textTheme.bodyMedium?.copyWith(
        fontStyle: FontStyle.italic,
        color: colorScheme.onSurface.withValues(alpha: 0.85),
      ),

      del: textTheme.bodyMedium?.copyWith(
        decoration: TextDecoration.lineThrough,
        color: colorScheme.onSurface.withValues(alpha: 0.6),
      ),

      a: textTheme.bodyMedium?.copyWith(
        color: colorScheme.primary,
        decoration: TextDecoration.underline,
        decorationColor: colorScheme.primary.withValues(alpha: 0.6),
      ),

      listBullet: textTheme.bodyMedium?.copyWith(
        color: colorScheme.primary,
        fontWeight: FontWeight.bold,
      ),

      code: textTheme.bodySmall?.copyWith(
        fontFamily: 'monospace',
        backgroundColor: colorScheme.surfaceContainerHighest,
        color: colorScheme.tertiary,
        letterSpacing: 0,
      ),

      codeblockDecoration: ShapeDecoration(
        color: colorScheme.surfaceContainerHighest,
        shape: AppShape.sm.copyWith(
          side: BorderSide(
            color: colorScheme.outline.withValues(alpha: 0.2),
            width: 1,
          ),
        ),
      ),

      codeblockPadding: const EdgeInsets.all(12),

      blockquote: textTheme.bodyMedium?.copyWith(
        color: colorScheme.onSurface.withValues(alpha: 0.7),
        fontStyle: FontStyle.italic,
        height: 1.5,
      ),

      blockquoteDecoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: colorScheme.primary.withValues(alpha: 0.5),
            width: 4,
          ),
        ),
      ),

      blockquotePadding: const EdgeInsets.only(left: 12, top: 4, bottom: 4),

      horizontalRuleDecoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: colorScheme.outline.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
      ),

      tableHead: textTheme.bodyMedium?.copyWith(
        fontWeight: FontWeight.bold,
        color: colorScheme.onSurface,
      ),

      tableBody: textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface),

      tableBorder: TableBorder.all(
        color: colorScheme.outline.withValues(alpha: 0.2),
        width: 1,
      ),

      tableCellsPadding: const EdgeInsets.all(8),

      checkbox: textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface),
    );
  }

  /// 获取帮助文档的Markdown样式
  /// (如果将来需要其他样式变体，可以在这里添加)
  static MarkdownStyleSheet getHelpDocumentStyle(BuildContext context) {
    // 可以基于 getNoticeContentStyle 进行调整
    // 例如：更大的标题、更宽松的间距等
    return getNoticeContentStyle(context);
  }
}
