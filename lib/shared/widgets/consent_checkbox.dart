import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_text_styles.dart';

/// A single consent row: checkbox on the left, rich-text label on the right.
///
/// Tapping the label area also toggles the checkbox (via [GestureDetector]).
/// The checkbox itself handles its own tap independently — no double-toggle.
///
/// Pass [links] to make specific label substrings tappable (e.g. "Terms").
class ConsentCheckbox extends StatelessWidget {
  final bool value;
  final ValueChanged<bool?> onChanged;
  final String plainText;
  final List<ConsentLink> links;
  final bool required;

  const ConsentCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    required this.plainText,
    this.links = const [],
    this.required = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Checkbox — handles its own tap
          SizedBox(
            width: 24,
            height: 24,
            child: Checkbox(
              value: value,
              onChanged: onChanged,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          const SizedBox(width: 10),
          // Label — tapping here also toggles
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(!value),
              child: RichText(text: _buildSpan()),
            ),
          ),
        ],
      ),
    );
  }

  TextSpan _buildSpan() {
    if (links.isEmpty) {
      return TextSpan(
        text: plainText,
        style: AppTextStyles.body,
      );
    }

    final spans = <InlineSpan>[];
    String remaining = plainText;

    for (final link in links) {
      final idx = remaining.indexOf(link.label);
      if (idx == -1) continue;

      // Text before the link
      if (idx > 0) {
        spans.add(TextSpan(
          text: remaining.substring(0, idx),
          style: AppTextStyles.body,
        ));
      }
      // Tappable link span
      spans.add(TextSpan(
        text: link.label,
        style: AppTextStyles.link,
        recognizer: TapGestureRecognizer()..onTap = link.onTap,
      ));
      remaining = remaining.substring(idx + link.label.length);
    }

    // Remainder after all links
    if (remaining.isNotEmpty) {
      spans.add(TextSpan(
        text: remaining,
        style: AppTextStyles.body,
      ));
    }

    return TextSpan(children: spans);
  }
}

/// Describes a tappable substring inside a [ConsentCheckbox] label.
class ConsentLink {
  final String label;
  final VoidCallback? onTap;

  const ConsentLink({required this.label, this.onTap});
}
