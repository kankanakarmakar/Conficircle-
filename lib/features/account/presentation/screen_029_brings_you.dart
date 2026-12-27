import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tour_tokens.dart';
import '../../onboarding/intake/audio/intake_audio_service.dart';
import '../../onboarding/intake/data/intake_state.dart';
import '../../onboarding/intake/widgets/intake_shared_widgets.dart';
import '../widgets/account_form_widgets.dart';

/// Screen 029 — What brings you to ConfiCircle? (Authenticated Confirmation)
///
/// Reuses Screen 007's exact four checkbox options and sound cues. Prefills any
/// previous selections made as a guest so the user can confirm or edit them,
/// then advances to Screen 030 on Next.
class Screen029BringsYou extends ConsumerWidget {
  const Screen029BringsYou({super.key});

  static const List<({String id, String label, IconData icon})> _options = [
    (
      id: 'solve_problem',
      label: "I want to find a solution to a problem I'm facing.",
      icon: Icons.extension_outlined,
    ),
    (
      id: 'achieve_goal',
      label: 'I want to find ways to achieve a goal.',
      icon: Icons.track_changes_outlined,
    ),
    (
      id: 'feel_stuck',
      label: "I feel stuck and want to understand what's holding me back and how to move forward.",
      icon: Icons.alt_route_rounded,
    ),
    (
      id: 'exploring',
      label: "I'm just exploring.",
      icon: Icons.explore_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedIds = ref.watch(selectedReasonsProvider);
    final isMuted = ref.watch(intakeMutedProvider);
    final audio = ref.read(intakeAudioProvider)..setMuted(isMuted);

    return AccountScaffold(
      progressFraction: 0.90,
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/onboarding/screen-028');
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'What brings you to ConfiCircle?',
            style: TextStyle(
              fontFamily: TourTypography.sansFamily,
              fontSize: 25,
              fontWeight: FontWeight.w700,
              height: 1.15,
              letterSpacing: -0.4,
              color: Color(0xFF142447),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            selectedIds.isNotEmpty
                ? 'Confirm or update what you picked earlier.'
                : 'Select all that apply.',
            style: const TextStyle(
              fontFamily: TourTypography.sansFamily,
              fontSize: 14,
              color: Color(0xFF4F6286),
            ),
          ),
          const SizedBox(height: 14),

          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                children: [
                  for (var i = 0; i < _options.length; i++) ...[
                    IntakeCheckboxCard(
                      label: _options[i].label,
                      selected: selectedIds.contains(_options[i].id),
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: Color(0xFFE8EFFA),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _options[i].icon,
                          size: 20,
                          color: const Color(0xFF214296),
                        ),
                      ),
                      onTap: () {
                        final id = _options[i].id;
                        final wasSelected = selectedIds.contains(id);
                        ref.read(selectedReasonsProvider.notifier).toggle(id);
                        if (wasSelected) {
                          audio.playCheckboxDeselect();
                        } else {
                          audio.playCheckboxSelect();
                        }
                      },
                    ),
                    if (i < _options.length - 1) const SizedBox(height: 11),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          AccountPrimaryButton(
            label: 'Next',
            isEnabled: selectedIds.isNotEmpty,
            onPressed: () {
              audio.playApplyConfirmation();
              HapticFeedback.lightImpact();
              context.go('/onboarding/screen-037');
            },
          ),
        ],
      ),
    );
  }
}
