import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/tour_tokens.dart';
import '../../explore/audio/explore_audio_service.dart';
import '../../explore/data/explore_models.dart';
import '../../explore/widgets/emotional_avatar.dart';
import '../../onboarding/intake/data/intake_state.dart';
import '../data/account_state.dart';
import '../widgets/account_form_widgets.dart';

/// Screen 037 — Profile Creation Success.
///
/// Celebrates account/profile completion with the animated guide, plays a
/// confirmation chime when sound is enabled, and offers either
/// "Explore ConfiCircle" (→ Screen 038) or "Continue with my last action"
/// (→ Screen 021) when account setup interrupted a personal task save.
class Screen037ProfileSuccess extends ConsumerStatefulWidget {
  const Screen037ProfileSuccess({super.key, this.interruptedProblemId});

  final String? interruptedProblemId;

  @override
  ConsumerState<Screen037ProfileSuccess> createState() =>
      _Screen037ProfileSuccessState();
}

class _Screen037ProfileSuccessState
    extends ConsumerState<Screen037ProfileSuccess>
    with SingleTickerProviderStateMixin {
  late final AnimationController _celebrateController;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _celebrateController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _scaleAnim = CurvedAnimation(
      parent: _celebrateController,
      curve: Curves.easeOutBack,
    );
    _fadeAnim = CurvedAnimation(
      parent: _celebrateController,
      curve: Curves.easeOutCubic,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(isLoggedInProvider.notifier).logIn();
      final isMuted = ref.read(intakeMutedProvider);
      (ref.read(exploreAudioProvider)..setMuted(isMuted)).playCompletionChime();
      _celebrateController.forward();
    });
  }

  @override
  void dispose() {
    _celebrateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountOnboardingProvider);
    final useMale = account.gender == 'Male';
    final pendingProblemId = widget.interruptedProblemId;
    final hasInterruptedAction =
        pendingProblemId != null && pendingProblemId.isNotEmpty;

    return AccountScaffold(
      progressFraction: 1.0,
      onBack: () {},
      child: Column(
        children: [
          const Spacer(),
          ScaleTransition(
            scale: _scaleAnim,
            child: FadeTransition(
              opacity: _fadeAnim,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 28,
                ),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFDCE5F4)),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.darkBlue.withValues(alpha: 0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 112,
                          height: 112,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFFE3F4EC),
                            border: Border.all(
                              color: const Color(0xFF9CD9B9),
                              width: 2,
                            ),
                          ),
                        ),
                        EmotionalAvatar(
                          emotion: AvatarEmotion.happy,
                          useMale: useMale,
                          size: 92,
                        ),
                        Positioned(
                          right: 6,
                          bottom: 6,
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0xFF1B7A4B),
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              size: 17,
                              color: AppColors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Profile Created!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: TourTypography.sansFamily,
                        fontSize: 23,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: AppColors.nearBlackText,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      "Congratulations! Your profile has been successfully created. You're all set to explore ConfiCircle and take your next step towards personal and professional growth.",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: TourTypography.sansFamily,
                        fontSize: 14,
                        height: 1.45,
                        color: Color(0xFF4F6286),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Spacer(),
          FadeTransition(
            opacity: _fadeAnim,
            child: AccountPrimaryButton(
              label: hasInterruptedAction
                  ? 'Continue with my last action'
                  : 'Explore ConfiCircle',
              onPressed: () {
                if (hasInterruptedAction) {
                  context.go('/onboarding/walkthrough/$pendingProblemId/21');
                } else {
                  context.go('/onboarding/screen-038');
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
