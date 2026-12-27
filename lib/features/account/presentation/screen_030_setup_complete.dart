import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tour_tokens.dart';
import '../../explore/data/explore_models.dart';
import '../../explore/widgets/emotional_avatar.dart';
import '../data/account_state.dart';
import '../widgets/account_form_widgets.dart';

/// Screen 030 — Account Setup Complete handoff screen.
///
/// Marks the account active (`isLoggedInProvider` + infinite scroll buffer)
/// and returns smoothly to the user's pending destination or Screen 010.
class Screen030SetupComplete extends ConsumerWidget {
  const Screen030SetupComplete({super.key});

  void _finish(BuildContext context, WidgetRef ref) {
    ref.read(isLoggedInProvider.notifier).logIn();
    ref.read(exploreCatalogCountProvider.notifier).ensureLoggedInBuffer();
    final target = ref.read(accountOnboardingProvider).postAuthRedirectPath;
    context.go(target);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountOnboardingProvider);
    final useMale = ref.watch(userIsMaleAvatarProvider);
    final greetingName = account.firstName.trim().isNotEmpty
        ? ', ${account.firstName.trim()}'
        : '';

    return AccountScaffold(
      progressFraction: 1.0,
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/onboarding/screen-029');
        }
      },
      child: Column(
        children: [
          const Spacer(),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: TourColors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFDCE5F4)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF142447).withValues(alpha: 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                EmotionalAvatar(
                  emotion: AvatarEmotion.happy,
                  useMale: useMale,
                  size: 88,
                ),
                const SizedBox(height: 16),
                Text(
                  "You're all set$greetingName!",
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: TourTypography.sansFamily,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: Color(0xFF142447),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Your ConfiCircle account and preferences are ready. All topics and saved action plans are now unlocked.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: TourTypography.sansFamily,
                    fontSize: 14.2,
                    height: 1.42,
                    color: Color(0xFF4F6286),
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          AccountPrimaryButton(
            label: 'Start Exploring',
            onPressed: () => _finish(context, ref),
          ),
        ],
      ),
    );
  }
}
