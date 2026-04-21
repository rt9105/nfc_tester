import 'dart:convert';
import 'package:flutter/material.dart';

class JsonViewer extends StatelessWidget {
  final Map<String, dynamic> json;
  const JsonViewer({super.key, required this.json});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final prettyJson = const JsonEncoder.withIndent('  ').convert(json);

    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _JsonTree(data: json, depth: 0),
            const Divider(height: 24),
            Row(
              children: [
                Icon(
                  Icons.code,
                  size: 14,
                  color: colorScheme.onSurface.withValues(alpha: 0.4),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: SelectableText(
                    prettyJson,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                      color: colorScheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _JsonTree extends StatefulWidget {
  final dynamic data;
  final int depth;

  const _JsonTree({required this.data, required this.depth});

  @override
  State<_JsonTree> createState() => _JsonTreeState();
}

class _JsonTreeState extends State<_JsonTree> {
  bool _expanded = true;

  static const _keyColors = [
    Color(0xFF1565C0),
    Color(0xFF00695C),
    Color(0xFF6A1B9A),
    Color(0xFFBF360C),
  ];

  Color _keyColor(int depth) => _keyColors[depth % _keyColors.length];

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final keyColor = isDark
        ? _keyColor(widget.depth).withValues(alpha: 0.85)
        : _keyColor(widget.depth);

    if (widget.data is Map<String, dynamic>) {
      final map = widget.data as Map<String, dynamic>;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.depth > 0)
            GestureDetector(
              onTap: () => setState(() => _expanded = !_expanded),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_down
                        : Icons.keyboard_arrow_right,
                    size: 16,
                    color: colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                  Text(
                    '{${map.length}}',
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                ],
              ),
            ),
          if (_expanded)
            Padding(
              padding: EdgeInsets.only(left: widget.depth > 0 ? 12 : 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: map.entries.map((entry) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${entry.key}: ',
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: keyColor,
                            fontFamily: 'monospace',
                          ),
                        ),
                        Flexible(
                          child: _JsonTree(
                            data: entry.value,
                            depth: widget.depth + 1,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      );
    }

    if (widget.data is List) {
      final list = widget.data as List;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _expanded
                      ? Icons.keyboard_arrow_down
                      : Icons.keyboard_arrow_right,
                  size: 16,
                  color: colorScheme.onSurface.withValues(alpha: 0.5),
                ),
                Text(
                  '[${list.length}]',
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
              ],
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: list.asMap().entries.map((entry) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '[${entry.key}]: ',
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurface.withValues(alpha: 0.5),
                            fontFamily: 'monospace',
                          ),
                        ),
                        Flexible(
                          child: _JsonTree(
                            data: entry.value,
                            depth: widget.depth + 1,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      );
    }

    // Primitive values
    Color valueColor;
    String displayValue;

    if (widget.data == null) {
      valueColor = Colors.grey;
      displayValue = 'null';
    } else if (widget.data is bool) {
      valueColor = const Color(0xFF1976D2);
      displayValue = widget.data.toString();
    } else if (widget.data is num) {
      valueColor = const Color(0xFF2E7D32);
      displayValue = widget.data.toString();
    } else {
      valueColor = isDark
          ? const Color(0xFFFF7043)
          : const Color(0xFFC62828);
      displayValue = '"${widget.data}"';
    }

    return Text(
      displayValue,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: valueColor,
        fontFamily: 'monospace',
      ),
    );
  }
}
