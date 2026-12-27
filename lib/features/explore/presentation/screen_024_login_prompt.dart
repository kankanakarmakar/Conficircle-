import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/assets.dart';
import '../../../core/theme/tour_tokens.dart';
import '../../../core/widgets/phone_viewport_shell.dart';
import '../../onboarding/intake/data/intake_state.dart';
import '../audio/explore_audio_service.dart';

/// Screen 024 — Ask to Log In.
///
/// Renders a centered modal prompt over a gently blurred view of the underlying
/// screen, keeping the background still. Features a small Close control, a
/// prominent "Create Account" button (-> Screen 025), and a clearly visible
/// "Log in if you already have an account" link (-> Screen 031).
class Screen024LoginPrompt extends ConsumerStatefulWidget {
  const Screen024LoginPrompt({super.key});

  @override
  ConsumerState<Screen024LoginPrompt> createState() =>
      _Screen024LoginPromptState();
}

class _Screen024LoginPromptState extends ConsumerState<Screen024LoginPrompt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enterController;
  bool _createPressed = false;
  bool _loginPressed = false;

  @override
  void initState() {
    super.initState();
    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..forward();
  }

  @override
  void dispose() {
    _enterController.dispose();
    super.dispose();
  }

  void _dismiss() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/onboarding/screen-010');
    }
  }

  void _openCreateAccount() {
    final isMuted = ref.read(intakeMutedProvider);
    (ref.read(exploreAudioProvider)..setMuted(isMuted)).playForwardTone();
    HapticFeedback.lightImpact();
    if (context.canPop()) {
      context.pushReplacement('/onboarding/screen-025');
    } else {
      context.go('/onboarding/screen-025');
    }
  }

  void _openSignIn() {
    final isMuted = ref.read(intakeMutedProvider);
    (ref.read(exploreAudioProvider)..setMuted(isMuted)).playForwardTone();
    HapticFeedback.lightImpact();
    if (context.canPop()) {
      context.pushReplacement('/onboarding/screen-031');
    } else {
      context.go('/onboarding/screen-031');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PhoneViewportShell(
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedBuilder(
          animation: _enterController,
          builder: (context, child) {
            final t = Curves.easeOutCubic.transform(_enterController.value);
            return Stack(
              fit: StackFit.expand,
              children: [
                // Keep background still & blurred while prompt is open
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {},
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 7.0 * t, sigmaY: 7.0 * t),
                    child: Container(
                      color: const Color(0xFF0E1B3B)
                          .withValues(alpha: 0.40 * t),
                    ),
                  ),
                ),

                // Centered Ask-to-Log-In modal card
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Opacity(
                      opacity: t.clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: 0.94 + 0.06 * t,
                        child: child,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              // Guide character floating cleanly above top-right corner
              Positioned(
                right: 12,
                top: -86,
                width: 96,
                height: 92,
                child: Image.asset(
                  AppAssets.avatarFemale,
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                  cacheWidth: 400,
                  filterQuality: FilterQuality.medium,
                ),
              ),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 42, 20, 22),
                decoration: BoxDecoration(
                  color: TourColors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFDCE5F4)),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF142447).withValues(alpha: 0.16),
                      blurRadius: 28,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Log in to keep exploring',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: TourTypography.sansFamily,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: Color(0xFF142447),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Create a free account or sign in to unlock all Level 4 topics and save your progress.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: TourTypography.sansFamily,
                        fontSize: 13.8,
                        height: 1.4,
                        color: Color(0xFF4F6286),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Prominent Create Account button
                    AnimatedScale(
                      scale: _createPressed ? 0.96 : 1.0,
                      duration: const Duration(milliseconds: 85),
                      child: Listener(
                        onPointerDown: (_) =>
                            setState(() => _createPressed = true),
                        onPointerUp: (_) =>
                            setState(() => _createPressed = false),
                        onPointerCancel: (_) =>
                            setState(() => _createPressed = false),
                        child: SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF152447),
                              foregroundColor: TourColors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(25),
                              ),
                            ),
                            onPressed: _openCreateAccount,
                            child: const Text(
                              'Create Account',
                              style: TextStyle(
                                fontFamily: TourTypography.sansFamily,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Clearly visible Log in link
                    AnimatedScale(
                      scale: _loginPressed ? 0.96 : 1.0,
                      duration: const Duration(milliseconds: 85),
                      child: Listener(
                        onPointerDown: (_) =>
                            setState(() => _loginPressed = true),
                        onPointerUp: (_) =>
                            setState(() => _loginPressed = false),
                        onPointerCancel: (_) =>
                            setState(() => _loginPressed = false),
                        child: Semantics(
                          button: true,
                          label: 'Log in if you already have an account',
                          child: TextButton(
                            onPressed: _openSignIn,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                            ),
                            child: const Text(
                              'Log in if you already have an account',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: TourTypography.sansFamily,
                                fontSize: 13.8,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.underline,
                                color: Color(0xFF214296),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Floating lock emblem
              Positioned(
                top: -28,
                left: 30,
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: TourColors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFF214296),
                      width: 2.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF142447).withValues(alpha: 0.14),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.lock_rounded,
                    size: 26,
                    color: Color(0xFF214296),
                  ),
                ),
              ),

              // Small Close control to dismiss and return to exact underlying position
              Positioned(
                top: 10,
                right: 10,
                child: Semantics(
                  button: true,
                  label: 'Close',
                  child: InkWell(
                    onTap: _dismiss,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5FB),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFD5DFEF)),
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: Color(0xFF4F6286),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
