import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/tour_tokens.dart';
import '../../explore/widgets/emotional_avatar.dart';
import '../data/account_state.dart';
import '../widgets/account_form_widgets.dart';

/// Screen 038 — Home Dashboard (Release 1 placeholder).
///
/// Central landing screen for signed-in users displaying a welcome message
/// and an "Explore Problems" option that opens Screen 010.
class Screen038HomeDashboard extends ConsumerWidget {
  const Screen038HomeDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountOnboardingProvider);
    final firstName = account.firstName.trim();
    final useMale = account.gender == 'Male';
    final welcomeTitle = firstName.isEmpty
        ? 'Welcome to ConfiCircle'
        : 'Welcome, $firstName!';

    return AccountScaffold(
      progressFraction: 1.0,
      onBack: () => context.go('/onboarding/screen-010'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFDCE5F4)),
              boxShadow: [
                BoxShadow(
                  color: AppColors.darkBlue.withValues(alpha: 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    EmotionalAvatar(
                      emotion: AvatarEmotion.happy,
                      useMale: useMale,
                      size: 56,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE7EFFC),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'HOME DASHBOARD',
                              style: TextStyle(
                                fontFamily: TourTypography.sansFamily,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: AppColors.darkBlue,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            welcomeTitle,
                            style: const TextStyle(
                              fontFamily: TourTypography.sansFamily,
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                              color: AppColors.nearBlackText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  'Your personal growth hub is ready. Start by exploring practical problem walkthroughs and building your action plan.',
                  style: TextStyle(
                    fontFamily: TourTypography.sansFamily,
                    fontSize: 14,
                    height: 1.42,
                    color: Color(0xFF4F6286),
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          AccountPrimaryButton(
            label: 'Explore Problems',
            onPressed: () => context.go('/onboarding/screen-010'),
          ),
        ],
      ),
    );
  }
}
