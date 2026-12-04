import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// A row of 6 individual OTP digit boxes.
///
/// Focus management:
/// • Digit entered  → auto-advance to next box.
/// • Backspace on empty box → retreat to previous box and clear it.
/// • Paste of 6+ digits → distributed across all boxes automatically.
///
/// External callers can hold a [GlobalKey<OtpFieldRowState>] to call:
/// • [clearAll()] — wipes every box and returns focus to box 0.
/// • [fillWithCode(code)] — populates boxes from an SMS-detected code.
class OtpFieldRow extends StatefulWidget {
  final ValueChanged<String> onCompleted;
  final bool hasError;
  final VoidCallback? onChanged;

  const OtpFieldRow({
    super.key,
    required this.onCompleted,
    this.hasError = false,
    this.onChanged,
  });

  @override
  State<OtpFieldRow> createState() => OtpFieldRowState();
}

class OtpFieldRowState extends State<OtpFieldRow> {
  static const int _length = 6;

  final List<TextEditingController> _controllers =
      List.generate(_length, (_) => TextEditingController());
  final List<FocusNode> _focusNodes =
      List.generate(_length, (_) => FocusNode());

  /// The current concatenated OTP string (may be less than 6 chars).
  String get otp => _controllers.map((c) => c.text).join();

  /// Clears all boxes and moves focus back to the first box.
  void clearAll() {
    for (final c in _controllers) {
      c.clear();
    }
    if (mounted) {
      _focusNodes[0].requestFocus();
    }
  }

  /// Distributes [code] across the boxes (used by SMS auto-fill).
  void fillWithCode(String code) {
    final digits = code.replaceAll(RegExp(r'[^0-9]'), '');
    for (int i = 0; i < _length && i < digits.length; i++) {
      _controllers[i].text = digits[i];
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _onChanged(int index, String value) {
    if (value.isEmpty) {
      // The field was cleared manually (e.g. user selected-all and deleted).
      // Backspace-on-empty is handled by _onKeyEvent below.
      widget.onChanged?.call();
      return;
    }

    // Handle paste: user pasted multiple digits into a single box.
    if (value.length > 1) {
      _distributePaste(value, startIndex: index);
      return;
    }

    // Single digit entered → advance focus.
    if (index < _length - 1) {
      _focusNodes[index + 1].requestFocus();
    } else {
      _focusNodes[index].unfocus();
    }

    widget.onChanged?.call();
    _checkComplete();
  }

  /// Distributes pasted digits starting from [startIndex].
  void _distributePaste(String value, {int startIndex = 0}) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    for (int i = startIndex; i < _length && (i - startIndex) < digits.length; i++) {
      _controllers[i].text = digits[i - startIndex];
    }
    final lastFilled = startIndex + digits.length - 1;
    final focusTarget = lastFilled < _length - 1 ? lastFilled + 1 : _length - 1;
    _focusNodes[focusTarget].requestFocus();
    widget.onChanged?.call();
    _checkComplete();
    if (mounted) setState(() {});
  }

  KeyEventResult _onKeyEvent(int index, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.backspace) {
      if (_controllers[index].text.isEmpty && index > 0) {
        // Retreat: clear previous box and move focus there.
        _controllers[index - 1].clear();
        _focusNodes[index - 1].requestFocus();
        widget.onChanged?.call();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  void _checkComplete() {
    final current = otp;
    if (current.length == _length) {
      widget.onCompleted(current);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(_length, _buildBox),
    );
  }

  Widget _buildBox(int index) {
    return Focus(
      onKeyEvent: (_, event) => _onKeyEvent(index, event),
      child: SizedBox(
        width: 46,
        height: 56,
        child: TextFormField(
          controller: _controllers[index],
          focusNode: _focusNodes[index],
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 1,
          style: AppTextStyles.subtitle.copyWith(
            fontSize: 22,
            color: AppColors.primary,
          ),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (value) => _onChanged(index, value),
          decoration: InputDecoration(
            counterText: '',
            filled: true,
            fillColor: widget.hasError
                ? AppColors.error.withValues(alpha: 0.06)
                : AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: widget.hasError ? AppColors.error : AppColors.surface,
                width: 1.5,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: widget.hasError ? AppColors.error : AppColors.surface,
                width: 1.5,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: widget.hasError ? AppColors.error : AppColors.primary,
                width: 2,
              ),
            ),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ),
    );
  }
}
