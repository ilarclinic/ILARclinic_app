import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Displays a centered modal loading indicator over the screen while an async
/// action runs, guaranteeing dismissal in `finally` once the action completes.
class CenterLoadingOverlay {
  CenterLoadingOverlay._();

  static Future<T> run<T>(
    BuildContext context,
    Future<T> Function() action, {
    String message = 'Please wait...',
  }) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    var dialogOpen = true;

    // Show non-dismissible centered loader on the root overlay
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      useRootNavigator: true,
      builder: (_) => PopScope(
        canPop: false,
        child: Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.14),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 34,
                    height: 34,
                    child: CircularProgressIndicator(
                      strokeWidth: 3.2,
                      color: Color(0xFF034DA2),
                    ),
                  ),
                  if (message.trim().isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ).then((_) => dialogOpen = false);

    try {
      return await action();
    } finally {
      if (dialogOpen && navigator.mounted) {
        navigator.pop();
      }
    }
  }
}
