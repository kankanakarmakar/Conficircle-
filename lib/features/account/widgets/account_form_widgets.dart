import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/tour_tokens.dart';
import '../../../core/widgets/phone_viewport_shell.dart';
import '../../onboarding/intake/audio/intake_audio_service.dart';
import '../../onboarding/intake/data/intake_state.dart';

/// Shared gradient shell + top back/progress/mute chrome for account and
/// profile onboarding screens (`Screen025`–`Screen031`).
class AccountScaffold extends ConsumerWidget {
  const AccountScaffold({
    super.key,
    required this.onBack,
    required this.child,
    this.progressFraction = 0.0,
    this.showProgressBar = true,
  });

  final VoidCallback onBack;
  final Widget child;
  final double progressFraction;
  final bool showProgressBar;

  static const Color _bgTop = Color(0xFFF1F5FB);
  static const Color _bgBottom = Color(0xFFE5ECF7);
  static const Color _brandBlue = Color(0xFF214296);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMuted = ref.watch(intakeMutedProvider);

    return PhoneViewportShell(
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_bgTop, _bgBottom],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Semantics(
                        button: true,
                        label: 'Back',
                        child: InkWell(
                          onTap: onBack,
                          borderRadius: BorderRadius.circular(20),
                          child: const SizedBox(
                            width: 40,
                            height: 40,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Icon(
                                Icons.arrow_back_rounded,
                                size: 24,
                                color: _brandBlue,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (showProgressBar) ...[
                        const SizedBox(width: 4),
                        Container(
                          width: 96,
                          height: 6,
                          decoration: BoxDecoration(
                            color: const Color(0xFFD0D9EA),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              width: 96 * progressFraction.clamp(0.0, 1.0),
                              height: 6,
                              decoration: BoxDecoration(
                                color: _brandBlue,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ),
                      ],
                      const Spacer(),
                      Semantics(
                        button: true,
                        label: isMuted ? 'Unmute audio' : 'Mute audio',
                        child: InkWell(
                          onTap: () {
                            ref.read(intakeMutedProvider.notifier).toggle();
                            ref.read(intakeAudioProvider).setMuted(!isMuted);
                          },
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: TourColors.white.withValues(alpha: 0.78),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFD5DFEF),
                              ),
                            ),
                            child: Icon(
                              isMuted
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                              size: 18,
                              color: _brandBlue,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(child: child),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Labeled form field with clear inline validation message beside/below label
/// and red highlight border when correction is required.
class AccountTextField extends StatelessWidget {
  const AccountTextField({
    super.key,
    required this.label,
    required this.controller,
    required this.hintText,
    this.errorText,
    this.prefixIcon,
    this.suffixIcon,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.optionalTag = false,
    this.onChanged,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final String hintText;
  final String? errorText;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool optionalTag;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null && errorText!.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: const TextStyle(
                fontFamily: TourTypography.sansFamily,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF142447),
              ),
            ),
            if (optionalTag) ...[
              const SizedBox(width: 6),
              const Text(
                '(optional)',
                style: TextStyle(
                  fontFamily: TourTypography.sansFamily,
                  fontSize: 11.5,
                  color: Color(0xFF6B7B96),
                ),
              ),
            ],
            if (hasError) ...[
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  errorText!,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontFamily: TourTypography.sansFamily,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.coralRed,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          style: const TextStyle(
            fontFamily: TourTypography.sansFamily,
            fontSize: 14,
            color: Color(0xFF142447),
          ),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(
              fontFamily: TourTypography.sansFamily,
              fontSize: 13.5,
              color: Color(0xFF8A96AC),
            ),
            prefixIcon: prefixIcon != null
                ? Icon(
                    prefixIcon,
                    size: 19,
                    color: hasError
                        ? AppColors.coralRed
                        : const Color(0xFF214296),
                  )
                : null,
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: hasError
                ? AppColors.coralRed.withValues(alpha: 0.04)
                : TourColors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12.5,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: hasError ? AppColors.coralRed : const Color(0xFFC8D5EA),
                width: hasError ? 1.5 : 1.0,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: hasError ? AppColors.coralRed : const Color(0xFFC8D5EA),
                width: hasError ? 1.5 : 1.0,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: hasError ? AppColors.coralRed : const Color(0xFF214296),
                width: 1.6,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Primary pill CTA button with tactile 90ms press scale and loading state.
class AccountPrimaryButton extends StatefulWidget {
  const AccountPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isEnabled = true,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isEnabled;
  final bool isLoading;

  @override
  State<AccountPrimaryButton> createState() => _AccountPrimaryButtonState();
}

class _AccountPrimaryButtonState extends State<AccountPrimaryButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.isEnabled && !widget.isLoading;

    return AnimatedScale(
      scale: _pressed && active ? 0.96 : 1.0,
      duration: const Duration(milliseconds: 90),
      curve: Curves.easeOutCubic,
      child: Listener(
        onPointerDown: (_) => setState(() => _pressed = true),
        onPointerUp: (_) => setState(() => _pressed = false),
        onPointerCancel: (_) => setState(() => _pressed = false),
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: active
                  ? const Color(0xFF152447)
                  : const Color(0xFFB5C2D6),
              foregroundColor: TourColors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(26),
              ),
            ),
            onPressed: active ? widget.onPressed : null,
            child: widget.isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.3,
                      color: TourColors.white,
                    ),
                  )
                : Text(
                    widget.label,
                    style: const TextStyle(
                      fontFamily: TourTypography.sansFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
