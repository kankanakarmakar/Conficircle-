import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tour_tokens.dart';
import '../../onboarding/intake/audio/intake_audio_service.dart';
import '../../onboarding/intake/data/intake_state.dart';
import '../../onboarding/intake/widgets/intake_shared_widgets.dart';
import '../data/account_state.dart';
import '../widgets/account_form_widgets.dart';

/// Screen 027 — Tell us about yourself.
///
/// Multi-select role checkboxes (Working Professional, Entrepreneur, Business
/// Owner, College Student, Research Scholar) reusing Screen 007's sound cues.
/// When 2+ roles are selected, fades in the optional primary-focus question
/// using only the selected roles.
class Screen027TellUsAboutYourself extends ConsumerWidget {
  const Screen027TellUsAboutYourself({super.key});

  static IconData _iconForRole(ProfileRole role) {
    return switch (role) {
      ProfileRole.workingProfessional => Icons.work_outline_rounded,
      ProfileRole.entrepreneur => Icons.rocket_launch_outlined,
      ProfileRole.businessOwner => Icons.storefront_outlined,
      ProfileRole.collegeStudent => Icons.school_outlined,
      ProfileRole.researchScholar => Icons.biotech_outlined,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountOnboardingProvider);
    final selected = account.selectedRoles;
    final isMuted = ref.watch(intakeMutedProvider);
    final audio = ref.read(intakeAudioProvider)..setMuted(isMuted);

    return AccountScaffold(
      progressFraction: 0.54,
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/onboarding/screen-026');
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tell us about yourself',
            style: TextStyle(
              fontFamily: TourTypography.sansFamily,
              fontSize: 25,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: Color(0xFF142447),
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Which of these describe you?',
            style: TextStyle(
              fontFamily: TourTypography.sansFamily,
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: Color(0xFF4F6286),
            ),
          ),
          const SizedBox(height: 12),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFEEF4FD),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: TourColors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFD5E2F8)),
                  ),
                  child: const Icon(
                    Icons.star_border_rounded,
                    size: 18,
                    color: Color(0xFF1F54C9),
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Select all that apply, then choose your Primary role.',
                        style: TextStyle(
                          fontFamily: TourTypography.sansFamily,
                          fontSize: 12.2,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF142447),
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Your Primary role will be used as your default.',
                        style: TextStyle(
                          fontFamily: TourTypography.sansFamily,
                          fontSize: 11.5,
                          color: Color(0xFF4F6286),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final role in ProfileRole.values) ...[
                    _RolePrimaryCheckboxCard(
                      label: role.label,
                      icon: _iconForRole(role),
                      isSelected: selected.contains(role),
                      isPrimary: account.primaryFocusRole == role,
                      onToggleSelect: () {
                        final wasSelected = selected.contains(role);
                        ref
                            .read(accountOnboardingProvider.notifier)
                            .toggleRole(role);
                        if (wasSelected) {
                          audio.playCheckboxDeselect();
                        } else {
                          audio.playCheckboxSelect();
                        }
                      },
                      onSelectPrimary: () {
                        if (!selected.contains(role)) {
                          ref
                              .read(accountOnboardingProvider.notifier)
                              .toggleRole(role);
                        }
                        audio.playCheckboxSelect();
                        ref
                            .read(accountOnboardingProvider.notifier)
                            .setPrimaryFocusRole(role);
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          AccountPrimaryButton(
            label: 'Next',
            isEnabled: selected.isNotEmpty,
            onPressed: () => context.push('/onboarding/screen-028'),
          ),
        ],
      ),
    );
  }
}

class _RolePrimaryCheckboxCard extends StatelessWidget {
  const _RolePrimaryCheckboxCard({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.isPrimary,
    required this.onToggleSelect,
    required this.onSelectPrimary,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final bool isPrimary;
  final VoidCallback onToggleSelect;
  final VoidCallback onSelectPrimary;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onToggleSelect,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isPrimary ? const Color(0xFFEEF4FD) : TourColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isPrimary
                ? const Color(0xFF1F54C9)
                : const Color(0xFFD5DFEF),
            width: isPrimary ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: Color(0xFFE8EFFA),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 18, color: const Color(0xFF142447)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontFamily: TourTypography.sansFamily,
                  fontSize: 13.8,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF142447),
                ),
              ),
            ),
            GestureDetector(
              onTap: onSelectPrimary,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isPrimary
                              ? const Color(0xFF1F54C9)
                              : const Color(0xFF8A96AC),
                          width: 2,
                        ),
                      ),
                      child: isPrimary
                          ? Center(
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Color(0xFF1F54C9),
                                ),
                              ),
                            )
                          : null,
                    ),
                    if (isPrimary) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD9E8FF),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Primary',
                          style: TextStyle(
                            fontFamily: TourTypography.sansFamily,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1F54C9),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              width: 1,
              height: 22,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              color: const Color(0xFFDCE5F4),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF1F54C9)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF1F54C9)
                      : const Color(0xFF8A96AC),
                  width: 1.6,
                ),
              ),
              child: isSelected
                  ? const Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: TourColors.white,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
