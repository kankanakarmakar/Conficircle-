import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/assets.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/tour_tokens.dart';
import '../../../core/widgets/phone_viewport_shell.dart';
import '../../onboarding/intake/data/intake_state.dart';
import '../audio/explore_audio_service.dart';
import '../data/explore_models.dart';
import '../data/walkthrough_content.dart';
import '../widgets/answer_reaction_popup.dart';
import '../widgets/emotional_avatar.dart';
import '../widgets/walkthrough_chrome.dart';

/// Interactive walkthrough screens (`Screen012`..`Screen021`) implementing:
/// - `Screen012`: "What do you want?" radio path selector (when configured)
/// - `Screen013`–`Screen015`: Scenario Questions 1–3 of 3 with immediate option
///   highlight, Check Answer reveal, Happy/Sad interactive companion avatars,
///   cheer sound, and retained state when returning to Screen 011
/// - `Screen016`: Build Your Action Plan
/// - `Screen020`: Review Your Action Plan
/// - `Screen021`: Final Check-in & completion
class WalkthroughStepScreen extends ConsumerStatefulWidget {
  const WalkthroughStepScreen({
    super.key,
    required this.problemId,
    required this.stepNumber,
  });

  final String problemId;
  final int stepNumber;

  @override
  ConsumerState<WalkthroughStepScreen> createState() =>
      _WalkthroughStepScreenState();
}

class _RightAnswerFlashData {
  const _RightAnswerFlashData({
    required this.flashcardKey,
    required this.headline,
    required this.subtitle,
  });

  final String flashcardKey;
  final String headline;
  final String subtitle;
}

class _WalkthroughStepScreenState extends ConsumerState<WalkthroughStepScreen> {
  final TextEditingController _whatController = TextEditingController();
  final TextEditingController _successController = TextEditingController();
  late ScrollController _toolsScrollController;
  bool _showWhatError = false;
  _RightAnswerFlashData? _activeCelebration;

  static const Color _bgTop = Color(0xFFF1F6FC);
  static const Color _bgBottom = Color(0xFFE7EFFA);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final path in const [
      AppAssets.avatarFemaleHappy,
      AppAssets.avatarFemaleSad,
      AppAssets.avatarMaleHappy,
      AppAssets.avatarMaleSad,
    ]) {
      precacheImage(ResizeImage(AssetImage(path), width: 420), context);
    }
  }

  @override
  void initState() {
    super.initState();
    final savedToolsOffset =
        ref.read(toolsScrollOffsetProvider)[widget.problemId] ?? 0.0;
    _toolsScrollController = ScrollController(
      initialScrollOffset: savedToolsOffset,
    )..addListener(_onToolsScroll);
    _syncControllersFromSession();
    WidgetsBinding.instance.addPostFrameCallback((_) => _recordVisit());
  }

  void _onToolsScroll() {
    if (!_toolsScrollController.hasClients || widget.stepNumber != 16) return;
    ref
        .read(toolsScrollOffsetProvider.notifier)
        .save(widget.problemId, _toolsScrollController.offset);
  }

  @override
  void didUpdateWidget(covariant WalkthroughStepScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stepNumber != widget.stepNumber ||
        oldWidget.problemId != widget.problemId) {
      _showWhatError = false;
      _activeCelebration = null;
      if (oldWidget.problemId != widget.problemId) {
        _toolsScrollController
          ..removeListener(_onToolsScroll)
          ..dispose();
        final savedOffset =
            ref.read(toolsScrollOffsetProvider)[widget.problemId] ?? 0.0;
        _toolsScrollController = ScrollController(
          initialScrollOffset: savedOffset,
        )..addListener(_onToolsScroll);
      }
      _syncControllersFromSession();
      WidgetsBinding.instance.addPostFrameCallback((_) => _recordVisit());
    }
  }

  void _syncControllersFromSession() {
    final session =
        ref.read(walkthroughSessionMapProvider)[widget.problemId] ??
        const WalkthroughSessionState();
    if (_whatController.text != session.actionWhat) {
      _whatController.text = session.actionWhat;
    }
    if (_successController.text != session.actionSuccess) {
      _successController.text = session.actionSuccess;
    }
  }

  void _recordVisit() {
    if (!mounted) return;
    final problem = ProblemCatalog.findById(widget.problemId);
    final dotIdx = problem.dotIndexForStep(widget.stepNumber);
    // For Screens 012–016, the active step dot turns completed only when the
    // user confirms/checks/continues; steps 019+ advance progress immediately.
    final completedDots = widget.stepNumber <= 16 ? dotIdx : dotIdx + 1;
    ref
        .read(problemProgressMapProvider.notifier)
        .recordStepVisited(
          problemId: problem.id,
          dotIndexCompleted: completedDots,
          screenNumber: widget.stepNumber,
        );
  }

  @override
  void dispose() {
    _whatController.dispose();
    _successController.dispose();
    _toolsScrollController
      ..removeListener(_onToolsScroll)
      ..dispose();
    super.dispose();
  }

  void _completeWalkthrough(Level4Problem problem) {
    final isMuted = ref.read(intakeMutedProvider);
    final audio = ref.read(exploreAudioProvider)..setMuted(isMuted);
    audio.playCompletionChime();
    ref
        .read(problemProgressMapProvider.notifier)
        .markCompleted(problemId: problem.id, totalDots: problem.totalDots);
    context.go('/onboarding/screen-011/${problem.id}');
  }

  void _navigateNextStep(Level4Problem problem, int currentIndex) {
    final steps = problem.stepNumbers;
    if (currentIndex >= steps.length - 1) {
      _completeWalkthrough(problem);
      return;
    }
    final isMuted = ref.read(intakeMutedProvider);
    final audio = ref.read(exploreAudioProvider)..setMuted(isMuted);
    audio.playForwardTone();
    final nextStep = steps[currentIndex + 1];
    context.go('/onboarding/walkthrough/${problem.id}/$nextStep');
  }

  @override
  Widget build(BuildContext context) {
    final problem = ProblemCatalog.findById(widget.problemId);
    final steps = problem.stepNumbers;
    final idx = steps.indexOf(widget.stepNumber).clamp(0, steps.length - 1);
    final dotIdx = problem.dotIndexForStep(widget.stepNumber);
    final isPastAllDots = dotIdx >= problem.totalDots;

    final session =
        ref.watch(walkthroughSessionMapProvider)[problem.id] ??
        const WalkthroughSessionState();
    final likedIds = ref.watch(likedProblemIdsProvider);
    final isLiked = likedIds.contains(problem.id);
    final likeCount = problem.baseLikes + (isLiked ? 1 : 0);
    final useMale = ref.watch(userIsMaleAvatarProvider);

    final completedDots = dotIdx.clamp(0, problem.totalDots);
    final int? activeDotIndex = isPastAllDots ? null : dotIdx;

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
          child: Stack(
            fit: StackFit.expand,
            children: [
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      WalkthroughTopBar(
                        backLabel: 'Back to Problem Introduction',
                        onBack: () =>
                            context.go('/onboarding/screen-011/${problem.id}'),
                        totalDots: problem.totalDots,
                        completedDots: completedDots,
                        activeDotIndex: activeDotIndex,
                        isLiked: isLiked,
                        likeCount: likeCount,
                        showLikeCounter: true,
                        onToggleLike: () => ref
                            .read(likedProblemIdsProvider.notifier)
                            .toggle(problem.id),
                      ),
                      const SizedBox(height: 12),

                      Expanded(
                        child: switch (widget.stepNumber) {
                          12 => _buildScreen012GoalSelection(
                            problem: problem,
                            idx: idx,
                            session: session,
                            useMale: useMale,
                          ),
                          13 || 14 || 15 => _buildScenarioQuestionScreen(
                            problem: problem,
                            stepNumber: widget.stepNumber,
                            idx: idx,
                            session: session,
                            useMale: useMale,
                          ),
                          16 => _buildScreen016ToolsAndVideos(
                            problem: problem,
                            idx: idx,
                            session: session,
                          ),
                          19 => _buildActionPlanScreen(
                            problem: problem,
                            idx: idx,
                            session: session,
                            useMale: useMale,
                          ),
                          20 => _buildReviewPlanScreen(
                            problem: problem,
                            idx: idx,
                            session: session,
                            useMale: useMale,
                          ),
                          _ => _buildFinalCheckInScreen(
                            problem: problem,
                            idx: idx,
                            useMale: useMale,
                          ),
                        },
                      ),
                    ],
                  ),
                ),
              ),
              if (_activeCelebration != null)
                Positioned.fill(
                  child: RightAnswerFlashcardOverlay(
                    flashcardKey: _activeCelebration!.flashcardKey,
                    headline: _activeCelebration!.headline,
                    subtitle: _activeCelebration!.subtitle,
                    onDismissed: () {
                      if (mounted) {
                        setState(() => _activeCelebration = null);
                      }
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Screen 012 — Goal Selection
  Widget _buildScreen012GoalSelection({
    required Level4Problem problem,
    required int idx,
    required WalkthroughSessionState session,
    required bool useMale,
  }) {
    final options = WalkthroughContentCatalog.goalOptionsFor(problem);
    final defaultOption = options.cast<WalkthroughGoalOption?>().firstWhere(
      (g) => g!.isDefault,
      orElse: () => null,
    );
    final selectedId = session.selectedGoalId ?? defaultOption?.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          problem.goalQuestion,
          style: const TextStyle(
            fontFamily: TourTypography.sansFamily,
            fontSize: 24,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: AppColors.nearBlackText,
          ),
        ),
        const SizedBox(height: 12),

        // Context prompt card with companion avatar
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFDCE5F4)),
            boxShadow: [
              BoxShadow(
                color: AppColors.nearBlackText.withValues(alpha: 0.05),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              EmotionalAvatar(
                emotion: selectedId != null
                    ? AvatarEmotion.happy
                    : AvatarEmotion.neutral,
                useMale: useMale,
                size: 58,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      problem.category.toUpperCase(),
                      style: const TextStyle(
                        fontFamily: TourTypography.sansFamily,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: AppColors.lightBlue,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Choose the goal that matters most right now to tailor your 3 scenarios.',
                      style: TextStyle(
                        fontFamily: TourTypography.sansFamily,
                        fontSize: 13.5,
                        height: 1.35,
                        color: AppColors.nearBlackText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        Expanded(
          child: ListView.separated(
            physics: const BouncingScrollPhysics(),
            itemCount: options.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final opt = options[i];
              final isSelected = selectedId == opt.id;
              return Semantics(
                button: true,
                selected: isSelected,
                child: InkWell(
                  onTap: () {
                    final isMuted = ref.read(intakeMutedProvider);
                    (ref.read(
                      exploreAudioProvider,
                    )..setMuted(isMuted)).playSelectTick();
                    ref
                        .read(walkthroughSessionMapProvider.notifier)
                        .selectGoal(problem.id, opt.id);
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFE3F0FC)
                          : AppColors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.lightBlue
                            : const Color(0xFFD2DCEB),
                        width: isSelected ? 1.8 : 1.1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isSelected
                                ? AppColors.darkBlue
                                : Colors.transparent,
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.darkBlue
                                  : const Color(0xFF9AA8C0),
                              width: 1.8,
                            ),
                          ),
                          child: isSelected
                              ? const Center(
                                  child: Icon(
                                    Icons.circle,
                                    size: 8,
                                    color: AppColors.white,
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                opt.title,
                                style: const TextStyle(
                                  fontFamily: TourTypography.sansFamily,
                                  fontSize: 15.2,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.nearBlackText,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                opt.subtitle,
                                style: const TextStyle(
                                  fontFamily: TourTypography.sansFamily,
                                  fontSize: 12.8,
                                  height: 1.34,
                                  color: AppColors.darkGreyText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),

        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: selectedId != null
                  ? AppColors.darkBlue
                  : const Color(0xFFBFCADB),
              foregroundColor: AppColors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(26),
              ),
            ),
            onPressed: selectedId == null
                ? null
                : () {
                    final notifier = ref.read(
                      walkthroughSessionMapProvider.notifier,
                    );
                    if (session.selectedGoalId == null) {
                      notifier.selectGoal(problem.id, selectedId);
                    }
                    notifier.confirmGoal(problem.id);
                    ref
                        .read(problemProgressMapProvider.notifier)
                        .recordStepVisited(
                          problemId: problem.id,
                          dotIndexCompleted: idx + 1,
                          screenNumber: 12,
                        );
                    _navigateNextStep(problem, idx);
                  },
            child: const Text(
              'Next',
              style: TextStyle(
                fontFamily: TourTypography.sansFamily,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Screens 013, 014, 015 — "Question 1/2/3 of 3"
  Widget _buildScenarioQuestionScreen({
    required Level4Problem problem,
    required int stepNumber,
    required int idx,
    required WalkthroughSessionState session,
    required bool useMale,
  }) {
    final questions = WalkthroughContentCatalog.questionsFor(
      problem,
      session.selectedGoalId,
    );
    final qIndex = (stepNumber - 13).clamp(0, questions.length - 1);
    final question = questions[qIndex];

    final selectedOption = session.selectedOptionByStep[stepNumber];
    final isChecked = session.checkedSteps.contains(stepNumber);
    final isCorrect = isChecked && selectedOption == question.bestIndex;

    final emotion = !isChecked
        ? AvatarEmotion.neutral
        : (isCorrect ? AvatarEmotion.happy : AvatarEmotion.sad);

    const letters = ['A', 'B', 'C', 'D'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Question ${question.questionIndex} of 3',
          style: const TextStyle(
            fontFamily: TourTypography.sansFamily,
            fontSize: 24,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: AppColors.nearBlackText,
          ),
        ),
        const SizedBox(height: 12),

        // Scenario card matching Screen 013 reference (Avatar + Situation + Mini Illustration)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: !isChecked
                  ? const Color(0xFFDDE5F3)
                  : (isCorrect
                        ? AppColors.lightBlue
                        : AppColors.coralRed.withValues(alpha: 0.65)),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.nearBlackText.withValues(alpha: 0.06),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              EmotionalAvatar(emotion: emotion, useMale: useMale, size: 60),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  question.situation,
                  style: const TextStyle(
                    fontFamily: TourTypography.sansFamily,
                    fontSize: 13.8,
                    fontWeight: FontWeight.w500,
                    height: 1.32,
                    color: AppColors.nearBlackText,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ScenarioSceneIllustration(kind: question.sceneKind),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Four single-select options A–D anchored in place, with downward feedback below
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < question.options.length; i++) ...[
                  _ScenarioOptionCard(
                    letter: letters[i],
                    text: question.options[i],
                    isSelected: selectedOption == i,
                    isChecked: isChecked,
                    isBestAnswer: i == question.bestIndex,
                    onTap: isChecked
                        ? null
                        : () {
                            final isMuted = ref.read(intakeMutedProvider);
                            final audio = ref.read(exploreAudioProvider)
                              ..setMuted(isMuted);
                            final pickedCorrect = i == question.bestIndex;
                            if (pickedCorrect) {
                              audio.playCheerChime();
                              HapticFeedback.lightImpact();
                            } else {
                              audio.playWrongTone();
                              HapticFeedback.selectionClick();
                            }
                            final notifier = ref.read(
                              walkthroughSessionMapProvider.notifier,
                            );
                            notifier.selectAnswer(
                              problemId: problem.id,
                              stepNumber: stepNumber,
                              optionIndex: i,
                            );
                            notifier.checkAnswer(
                              problemId: problem.id,
                              stepNumber: stepNumber,
                            );
                            ref
                                .read(problemProgressMapProvider.notifier)
                                .recordStepVisited(
                                  problemId: problem.id,
                                  dotIndexCompleted:
                                      problem.dotIndexForStep(stepNumber) + 1,
                                  screenNumber: stepNumber,
                                );
                            if (pickedCorrect) {
                              const headlines = [
                                'Awesome!',
                                'Very Good!',
                                "You're Doing Great!",
                              ];
                              const subtitles = [
                                'WOW... you nailed that choice!',
                                'Sharp instinct — keep it rolling!',
                                'Great confidence on this scenario!',
                              ];
                              final idxVariant =
                                  (question.questionIndex - 1) %
                                  headlines.length;
                              setState(() {
                                _activeCelebration = _RightAnswerFlashData(
                                  flashcardKey:
                                      '${problem.id}_${stepNumber}_$i',
                                  headline: headlines[idxVariant],
                                  subtitle: subtitles[idxVariant],
                                );
                              });
                            } else {
                              setState(() => _activeCelebration = null);
                            }
                          },
                  ),
                  const SizedBox(height: 8),
                ],
                if (isChecked) ...[
                  const SizedBox(height: 4),
                  _PoppingReactionCard(
                    stepKey: '${stepNumber}_$selectedOption',
                    isCorrect: isCorrect,
                    useMale: useMale,
                    headline: isCorrect
                        ? question.cheerMessage
                        : 'Not quite — here is why',
                    justification: question.justificationFor(selectedOption),
                    keyTakeaway: question.keyTakeaway,
                  ),
                  const SizedBox(height: 4),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isChecked
                  ? AppColors.darkBlue
                  : const Color(0xFFBFCADB),
              foregroundColor: AppColors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(26),
              ),
            ),
            onPressed: isChecked ? () => _navigateNextStep(problem, idx) : null,
            child: const Text(
              'Next',
              style: TextStyle(
                fontFamily: TourTypography.sansFamily,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Screen 016 — Practical Tools & You May Like
  Widget _buildScreen016ToolsAndVideos({
    required Level4Problem problem,
    required int idx,
    required WalkthroughSessionState session,
  }) {
    final bundle = WalkthroughContentCatalog.resourcesFor(
      problem,
      session.selectedGoalId,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Practical Tools & You May Like',
          style: TextStyle(
            fontFamily: TourTypography.sansFamily,
            fontSize: 22.5,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: AppColors.nearBlackText,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Explore any tool or recommended resource below, or continue to build your action plan.',
          style: TextStyle(
            fontFamily: TourTypography.sansFamily,
            fontSize: 12.6,
            height: 1.32,
            color: AppColors.darkGreyText,
          ),
        ),
        const SizedBox(height: 12),

        Expanded(
          child: SingleChildScrollView(
            controller: _toolsScrollController,
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (bundle.tools.isNotEmpty) ...[
                  Row(
                    children: [
                      const Text(
                        'PRACTICAL TOOLS',
                        style: TextStyle(
                          fontFamily: TourTypography.sansFamily,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          color: AppColors.darkBlue,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'For this goal',
                        style: TextStyle(
                          fontFamily: TourTypography.sansFamily,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.darkGreyText.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (var r = 0; r < bundle.tools.length; r += 2) ...[
                    if (r > 0) const SizedBox(height: 9),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var c = 0; c < 2; c++) ...[
                            if (c > 0) const SizedBox(width: 9),
                            if (r + c < bundle.tools.length)
                              Expanded(
                                child: _buildToolGridTile(
                                  problem: problem,
                                  tool: bundle.tools[r + c],
                                ),
                              )
                            else
                              const Expanded(child: SizedBox.shrink()),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],

                if (bundle.tools.isNotEmpty && bundle.youMayLike.isNotEmpty)
                  const SizedBox(height: 18),

                if (bundle.youMayLike.isNotEmpty) ...[
                  Row(
                    children: [
                      const Text(
                        'YOU MAY LIKE',
                        style: TextStyle(
                          fontFamily: TourTypography.sansFamily,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          color: AppColors.coralRed,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Related insights',
                        style: TextStyle(
                          fontFamily: TourTypography.sansFamily,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.darkGreyText.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < bundle.youMayLike.length; i++) ...[
                    if (i > 0) const SizedBox(height: 9),
                    _buildYouMayLikeCard(
                      problem: problem,
                      item: bundle.youMayLike[i],
                    ),
                  ],
                ],
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.darkBlue,
              foregroundColor: AppColors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(26),
              ),
            ),
            onPressed: () {
              ref
                  .read(problemProgressMapProvider.notifier)
                  .recordStepVisited(
                    problemId: problem.id,
                    dotIndexCompleted: problem.dotIndexForStep(16) + 1,
                    screenNumber: 16,
                  );
              _navigateNextStep(problem, idx);
            },
            child: const Text(
              'Next',
              style: TextStyle(
                fontFamily: TourTypography.sansFamily,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildToolGridTile({
    required Level4Problem problem,
    required ToolResource tool,
  }) {
    final typeInfo = ExploreResourceType.tool;
    return _PressableResourceTile(
      onTap: () {
        final isMuted = ref.read(intakeMutedProvider);
        (ref.read(exploreAudioProvider)..setMuted(isMuted)).playForwardTone();
        context.push('/onboarding/screen-017/${problem.id}/${tool.id}');
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFDCE5F4)),
          boxShadow: [
            BoxShadow(
              color: AppColors.nearBlackText.withValues(alpha: 0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: typeInfo.badgeBackground,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(tool.icon, size: 19, color: typeInfo.accentColor),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: typeInfo.badgeBackground,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        typeInfo.displayLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: TourTypography.sansFamily,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: typeInfo.accentColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              tool.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: TourTypography.sansFamily,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                height: 1.22,
                color: AppColors.nearBlackText,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              tool.helpsWith,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: TourTypography.sansFamily,
                fontSize: 11.4,
                height: 1.28,
                color: AppColors.darkGreyText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildYouMayLikeCard({
    required Level4Problem problem,
    required ExploreResourceItem item,
  }) {
    final type = item.resourceType;
    final hasThumbnail =
        item.mediaType == ResourceMediaType.video ||
        item.mediaType == ResourceMediaType.image ||
        item.mediaType == ResourceMediaType.audio ||
        (item.thumbnailOverlay != null && item.thumbnailOverlay!.isNotEmpty);

    return _PressableResourceTile(
      onTap: () {
        final isMuted = ref.read(intakeMutedProvider);
        (ref.read(exploreAudioProvider)..setMuted(isMuted)).playForwardTone();
        // Destination strictly determined by Resource Type irrespective of Media Type.
        context.push('${type.routePrefix}/${problem.id}/${item.id}');
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFDCE5F4)),
          boxShadow: [
            BoxShadow(
              color: AppColors.nearBlackText.withValues(alpha: 0.045),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (hasThumbnail)
              Container(
                width: 82,
                height: 68,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.darkBlue, item.accentColor],
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: AppColors.white.withValues(alpha: 0.92),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        item.mediaType == ResourceMediaType.video
                            ? Icons.play_arrow_rounded
                            : (item.mediaType == ResourceMediaType.audio
                                  ? Icons.headphones_rounded
                                  : type.icon),
                        size: 18,
                        color: AppColors.nearBlackText,
                      ),
                    ),
                    if (item.thumbnailOverlay != null &&
                        item.thumbnailOverlay!.isNotEmpty)
                      Positioned(
                        left: 4,
                        right: 4,
                        bottom: 4,
                        child: Text(
                          item.thumbnailOverlay!,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: TourTypography.sansFamily,
                            fontSize: 8.6,
                            fontWeight: FontWeight.w700,
                            color: AppColors.white,
                            shadows: [
                              Shadow(color: Color(0xCC0A132B), blurRadius: 4),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              )
            else
              Container(
                width: 48,
                height: 54,
                decoration: BoxDecoration(
                  color: type.badgeBackground,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(type.icon, size: 22, color: type.accentColor),
              ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: type.badgeBackground,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(type.icon, size: 11, color: type.accentColor),
                        const SizedBox(width: 4),
                        Text(
                          type.displayLabel,
                          style: TextStyle(
                            fontFamily: TourTypography.sansFamily,
                            fontSize: 9.8,
                            fontWeight: FontWeight.w700,
                            color: type.accentColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: TourTypography.sansFamily,
                      fontSize: 13.4,
                      fontWeight: FontWeight.w700,
                      height: 1.22,
                      color: AppColors.nearBlackText,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: TourTypography.sansFamily,
                      fontSize: 11.4,
                      height: 1.28,
                      color: AppColors.darkGreyText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: Color(0xFF8E9DB8),
            ),
          ],
        ),
      ),
    );
  }

  /// Screen 019 — Interactive Action Plan Builder (Before -> After flow)
  Widget _buildActionPlanScreen({
    required Level4Problem problem,
    required int idx,
    required WalkthroughSessionState session,
    required bool useMale,
  }) {
    final spec = WalkthroughContentCatalog.actionPlanSpecFor(
      problem,
      session.selectedGoalId,
    );
    final date = session.actionDate ?? DateTime(2026, 12, 8);
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final dateLabel = '${months[date.month - 1]} ${date.day}, ${date.year}';

    final hasAction =
        session.actionWhat.trim().isNotEmpty ||
        _whatController.text.trim().isNotEmpty;
    final hasDatePicked = session.actionDate != null;
    final hasValidation =
        session.actionSuccess.trim().isNotEmpty ||
        _successController.text.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Build Your Action Plan',
                style: TextStyle(
                  fontFamily: TourTypography.sansFamily,
                  fontSize: 20.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: AppColors.nearBlackText,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: hasAction
                    ? const Color(0xFFE3F4EC)
                    : const Color(0xFFE7EFFC),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                hasAction
                    ? (hasValidation ? 'Plan ready' : 'Action ready')
                    : 'Drafting plan',
                style: TextStyle(
                  fontFamily: TourTypography.sansFamily,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: hasAction
                      ? const Color(0xFF1B7A4B)
                      : AppColors.darkBlue,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        Expanded(
          child: LayoutBuilder(
            builder: (_, constraints) {
              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Step 1 Card — Concrete Action with Gmail-style swipe-to-accept suggestion
                      _ActionBuilderStepCard(
                        stepLabel: 'Your Action',
                        title: 'What will you do next?',
                        isDone: hasAction,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _GmailSwipeSuggestionField(
                              controller: _whatController,
                              suggestionText: spec.suggestedAction,
                              maxLines: 2,
                              hasError: _showWhatError,
                              onAccepted: () {
                                final isMuted = ref.read(intakeMutedProvider);
                                (ref.read(
                                  exploreAudioProvider,
                                )..setMuted(isMuted)).playSelectTick();
                                HapticFeedback.lightImpact();
                              },
                              onChanged: (v) {
                                if (_showWhatError && v.trim().isNotEmpty) {
                                  setState(() => _showWhatError = false);
                                }
                                ref
                                    .read(
                                      walkthroughSessionMapProvider.notifier,
                                    )
                                    .updateActionPlan(
                                      problemId: problem.id,
                                      actionWhat: v,
                                    );
                              },
                            ),
                            if (_showWhatError)
                              const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text(
                                      'Please describe your next step',
                                      style: TextStyle(
                                        fontFamily: TourTypography.sansFamily,
                                        fontSize: 12,
                                        color: AppColors.coralRed,
                                      ),
                                    ),
                                    SizedBox(width: 5),
                                    Icon(
                                      Icons.error_rounded,
                                      size: 16,
                                      color: AppColors.coralRed,
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Step 2 Card — Date & Optional Time first, guidance para under time controls
                      _ActionBuilderStepCard(
                        stepLabel: 'Your Timeframe',
                        title: 'When will you do it?',
                        isDone: hasDatePicked,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: () async {
                                      final picked = await showDatePicker(
                                        context: context,
                                        initialDate: date,
                                        firstDate: DateTime(2024),
                                        lastDate: DateTime(2030),
                                      );
                                      if (picked != null && mounted) {
                                        ref
                                            .read(
                                              walkthroughSessionMapProvider
                                                  .notifier,
                                            )
                                            .updateActionPlan(
                                              problemId: problem.id,
                                              actionDate: picked,
                                            );
                                      }
                                    },
                                    borderRadius: BorderRadius.circular(11),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF8FAFE),
                                        borderRadius: BorderRadius.circular(11),
                                        border: Border.all(
                                          color: const Color(0xFFBFC8D8),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              dateLabel,
                                              style: const TextStyle(
                                                fontFamily:
                                                    TourTypography.sansFamily,
                                                fontSize: 13.2,
                                                color: AppColors.nearBlackText,
                                              ),
                                            ),
                                          ),
                                          const Icon(
                                            Icons.calendar_today_outlined,
                                            size: 15,
                                            color: AppColors.darkBlue,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                InkWell(
                                  onTap: () async {
                                    final picked = await showTimePicker(
                                      context: context,
                                      initialTime: const TimeOfDay(
                                        hour: 15,
                                        minute: 0,
                                      ),
                                    );
                                    if (picked != null && mounted) {
                                      ref
                                          .read(
                                            walkthroughSessionMapProvider
                                                .notifier,
                                          )
                                          .updateActionPlan(
                                            problemId: problem.id,
                                            actionTimeLabel: picked.format(
                                              context,
                                            ),
                                          );
                                    }
                                  },
                                  borderRadius: BorderRadius.circular(11),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEAF0FA),
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(
                                        color: const Color(0xFFD0DBEE),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.access_time_filled_rounded,
                                          size: 15,
                                          color: AppColors.darkBlue,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          session.actionTimeLabel ??
                                              'Optional time',
                                          style: const TextStyle(
                                            fontFamily:
                                                TourTypography.sansFamily,
                                            fontSize: 13.2,
                                            fontWeight: FontWeight.w500,
                                            color: AppColors.nearBlackText,
                                          ),
                                        ),
                                        if (session.actionTimeLabel !=
                                            null) ...[
                                          const SizedBox(width: 5),
                                          GestureDetector(
                                            onTap: () => ref
                                                .read(
                                                  walkthroughSessionMapProvider
                                                      .notifier,
                                                )
                                                .updateActionPlan(
                                                  problemId: problem.id,
                                                  clearActionTime: true,
                                                ),
                                            child: const Icon(
                                              Icons.cancel_rounded,
                                              size: 15,
                                              color: Color(0xFF9AA8C0),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3F7FD),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Text(
                                spec.suggestedTimeframeText,
                                style: const TextStyle(
                                  fontFamily: TourTypography.sansFamily,
                                  fontSize: 11.5,
                                  height: 1.25,
                                  color: Color(0xFF475878),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Step 3 Card — Achievement Validation Criterion with Gmail-style swipe-to-accept
                      _ActionBuilderStepCard(
                        stepLabel: 'Success Check',
                        title: "How will you know you've done it?",
                        isDone: hasValidation,
                        child: _GmailSwipeSuggestionField(
                          controller: _successController,
                          suggestionText: spec.achievementValidationExample,
                          maxLines: 2,
                          onAccepted: () {
                            final isMuted = ref.read(intakeMutedProvider);
                            (ref.read(
                              exploreAudioProvider,
                            )..setMuted(isMuted)).playSelectTick();
                            HapticFeedback.lightImpact();
                          },
                          onChanged: (v) => ref
                              .read(walkthroughSessionMapProvider.notifier)
                              .updateActionPlan(
                                problemId: problem.id,
                                actionSuccess: v,
                              ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Interactive Before -> After motivational summary placed at end of screen
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        decoration: BoxDecoration(
                          color: hasAction
                              ? const Color(0xFFE5F5EE)
                              : const Color(0xFFE3EEFD),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: hasAction
                                ? const Color(0xFF8FD4B2)
                                : const Color(0xFFC5D8F6),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                EmotionalAvatar(
                                  emotion: hasAction
                                      ? AvatarEmotion.happy
                                      : AvatarEmotion.neutral,
                                  useMale: useMale,
                                  size: 50,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: hasAction
                                              ? const Color(0xFF1B7A4B)
                                              : AppColors.darkBlue,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          hasAction
                                              ? 'ACTION SET'
                                              : 'PLANNING YOUR NEXT STEP',
                                          style: const TextStyle(
                                            fontFamily:
                                                TourTypography.sansFamily,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.7,
                                            color: AppColors.white,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        hasAction
                                            ? spec.afterActionCaption
                                            : spec.beforeActionCaption,
                                        style: const TextStyle(
                                          fontFamily: TourTypography.sansFamily,
                                          fontSize: 11.6,
                                          fontWeight: FontWeight.w600,
                                          height: 1.25,
                                          color: Color(0xFF314467),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              spec.motivationalMessage,
                              style: const TextStyle(
                                fontFamily: TourTypography.sansFamily,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                height: 1.32,
                                color: Color(0xFF283A5A),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),

        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.darkBlue,
              foregroundColor: AppColors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(26),
              ),
            ),
            onPressed: () {
              if (_whatController.text.trim().isEmpty) {
                setState(() => _showWhatError = true);
                return;
              }
              _navigateNextStep(problem, idx);
            },
            child: const Text(
              'Next',
              style: TextStyle(
                fontFamily: TourTypography.sansFamily,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Screen 020 — Interactive Action Plan Review
  Widget _buildReviewPlanScreen({
    required Level4Problem problem,
    required int idx,
    required WalkthroughSessionState session,
    required bool useMale,
  }) {
    final spec = WalkthroughContentCatalog.actionPlanSpecFor(
      problem,
      session.selectedGoalId,
    );
    final actionText = session.actionWhat.trim().isNotEmpty
        ? session.actionWhat.trim()
        : spec.suggestedAction;
    final date = session.actionDate ?? DateTime(2026, 12, 8);
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final timingText = session.actionTimeLabel != null
        ? '${months[date.month - 1]} ${date.day}, ${date.year} at ${session.actionTimeLabel}'
        : '${months[date.month - 1]} ${date.day}, ${date.year}';
    final successText = session.actionSuccess.trim().isNotEmpty
        ? session.actionSuccess.trim()
        : spec.achievementValidationExample;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Review Your\nAction Plan',
          style: TextStyle(
            fontFamily: TourTypography.sansFamily,
            fontSize: 25,
            fontWeight: FontWeight.w700,
            height: 1.15,
            letterSpacing: -0.4,
            color: AppColors.nearBlackText,
          ),
        ),
        const SizedBox(height: 10),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: const Color(0xFFE4EFFD),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              EmotionalAvatar(
                emotion: AvatarEmotion.happy,
                useMale: useMale,
                size: 54,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  spec.motivationalMessage,
                  style: const TextStyle(
                    fontFamily: TourTypography.sansFamily,
                    fontSize: 13.6,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                    color: AppColors.nearBlackText,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: const Color(0xFFDCE5F4)),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.nearBlackText.withValues(alpha: 0.06),
                        blurRadius: 16,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ReviewPlanRow(
                        icon: Icons.bolt_rounded,
                        title: 'Your action',
                        body: actionText,
                        onEdit: () => context.go(
                          '/onboarding/walkthrough/${problem.id}/19',
                        ),
                      ),
                      const Divider(height: 22, color: Color(0xFFEAF0FA)),
                      _ReviewPlanRow(
                        icon: Icons.calendar_month_rounded,
                        title: 'Planned timing',
                        body: timingText,
                        onEdit: () => context.go(
                          '/onboarding/walkthrough/${problem.id}/19',
                        ),
                      ),
                      const Divider(height: 22, color: Color(0xFFEAF0FA)),
                      _ReviewPlanRow(
                        icon: Icons.workspace_premium_outlined,
                        title: 'How you will know',
                        body: successText,
                        onEdit: () => context.go(
                          '/onboarding/walkthrough/${problem.id}/19',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 50,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.nearBlackText,
                    side: const BorderSide(
                      color: AppColors.darkBlue,
                      width: 1.5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                  onPressed: () =>
                      context.go('/onboarding/walkthrough/${problem.id}/19'),
                  child: const Text(
                    'Edit plan',
                    style: TextStyle(
                      fontFamily: TourTypography.sansFamily,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.darkBlue,
                    foregroundColor: AppColors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                  onPressed: () => _navigateNextStep(problem, idx),
                  child: const Text(
                    'Next',
                    style: TextStyle(
                      fontFamily: TourTypography.sansFamily,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Screen 021 — Final Check-in, Task Save & Completion
  Widget _buildFinalCheckInScreen({
    required Level4Problem problem,
    required int idx,
    required bool useMale,
  }) {
    final session =
        ref.watch(walkthroughSessionMapProvider)[problem.id] ??
        const WalkthroughSessionState();
    final completionSpec = WalkthroughContentCatalog.completionSpecFor(
      problem,
      session.selectedGoalId,
    );
    final actionSpec = WalkthroughContentCatalog.actionPlanSpecFor(
      problem,
      session.selectedGoalId,
    );
    final isLoggedIn = ref.watch(isLoggedInProvider);

    if (completionSpec == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'You Are Ready!',
            style: TextStyle(
              fontFamily: TourTypography.sansFamily,
              fontSize: 25,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: AppColors.nearBlackText,
            ),
          ),
          const SizedBox(height: 14),

          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFFDCE5F4)),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.nearBlackText.withValues(alpha: 0.06),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  EmotionalAvatar(
                    emotion: AvatarEmotion.happy,
                    useMale: useMale,
                    size: 86,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    problem.statement,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: TourTypography.sansFamily,
                      fontSize: 17.5,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                      color: AppColors.nearBlackText,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    problem.takeaway,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: TourTypography.sansFamily,
                      fontSize: 14,
                      height: 1.42,
                      color: AppColors.darkGreyText,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.darkBlue,
                foregroundColor: AppColors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
              ),
              onPressed: () => _navigateNextStep(problem, idx),
              child: const Text(
                'Complete Screen021',
                style: TextStyle(
                  fontFamily: TourTypography.sansFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      );
    }

    final plannedAction = session.actionWhat.trim().isNotEmpty
        ? session.actionWhat.trim()
        : actionSpec.suggestedAction;

    Future<void> handleSaveTask() async {
      if (!isLoggedIn) {
        final signedIn = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text(
              'Sign in to save your task',
              style: TextStyle(
                fontFamily: TourTypography.sansFamily,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.nearBlackText,
              ),
            ),
            content: const Text(
              'Saving your action plan and reminder to your personal tasks requires a quick sign-in.',
              style: TextStyle(
                fontFamily: TourTypography.sansFamily,
                fontSize: 13.8,
                height: 1.4,
                color: AppColors.darkGreyText,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.darkBlue,
                  foregroundColor: AppColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                onPressed: () {
                  ref.read(isLoggedInProvider.notifier).logIn();
                  Navigator.of(dialogContext).pop(true);
                },
                child: const Text('Sign in & Save'),
              ),
            ],
          ),
        );
        if (signedIn != true || !mounted) return;
      }

      final message = session.reminderEnabled
          ? completionSpec.taskSavedWithReminderMessage
          : completionSpec.taskSavedWithoutReminderMessage;
      ref
          .read(walkthroughSessionMapProvider.notifier)
          .markTaskSaved(problemId: problem.id, confirmationMessage: message);
      _completeWalkthrough(problem);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'You Are Ready!',
          style: TextStyle(
            fontFamily: TourTypography.sansFamily,
            fontSize: 25,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: AppColors.nearBlackText,
          ),
        ),
        const SizedBox(height: 12),

        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFFDCE5F4)),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.nearBlackText.withValues(alpha: 0.06),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  EmotionalAvatar(
                    emotion: AvatarEmotion.happy,
                    useMale: useMale,
                    size: 76,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    completionSpec.customOnscreenMessage,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: TourTypography.sansFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      height: 1.34,
                      color: AppColors.nearBlackText,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F7FD),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFDCE5F4)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'YOUR PLANNED TASK',
                          style: TextStyle(
                            fontFamily: TourTypography.sansFamily,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                            color: AppColors.darkBlue,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          plannedAction,
                          style: const TextStyle(
                            fontFamily: TourTypography.sansFamily,
                            fontSize: 13.8,
                            fontWeight: FontWeight.w600,
                            height: 1.35,
                            color: AppColors.nearBlackText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9FBFF),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFDCE5F4)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.notifications_active_outlined,
                          size: 20,
                          color: AppColors.darkBlue,
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Add a reminder before rehearsal',
                            style: TextStyle(
                              fontFamily: TourTypography.sansFamily,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.nearBlackText,
                            ),
                          ),
                        ),
                        Switch.adaptive(
                          value: session.reminderEnabled,
                          activeTrackColor: AppColors.darkBlue,
                          onChanged: (val) => ref
                              .read(walkthroughSessionMapProvider.notifier)
                              .setReminderEnabled(
                                problemId: problem.id,
                                enabled: val,
                              ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.darkBlue,
              foregroundColor: AppColors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(25),
              ),
            ),
            onPressed: handleSaveTask,
            child: Text(
              isLoggedIn ? 'Save as a task' : 'Sign in & Save as a task',
              style: const TextStyle(
                fontFamily: TourTypography.sansFamily,
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          height: 44,
          child: TextButton(
            onPressed: () {
              ref
                  .read(walkthroughSessionMapProvider.notifier)
                  .clearSavedConfirmation(problem.id);
              _completeWalkthrough(problem);
            },
            child: const Text(
              'Finish without saving',
              style: TextStyle(
                fontFamily: TourTypography.sansFamily,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.darkGreyText,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ScenarioOptionCard extends StatelessWidget {
  const _ScenarioOptionCard({
    required this.letter,
    required this.text,
    required this.isSelected,
    required this.isChecked,
    required this.isBestAnswer,
    required this.onTap,
  });

  final String letter;
  final String text;
  final bool isSelected;
  final bool isChecked;
  final bool isBestAnswer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    Color bg = AppColors.white;
    Color border = const Color(0xFFC9D3E3);
    double borderWidth = 1.2;

    if (!isChecked) {
      if (isSelected) {
        bg = const Color(0xFFE3F1FC);
        border = AppColors.lightBlue;
        borderWidth = 1.8;
      }
    } else {
      if (isBestAnswer) {
        bg = const Color(0xFFE3F1FC);
        border = AppColors.darkBlue;
        borderWidth = 2.0;
      } else if (isSelected) {
        bg = AppColors.coralRed.withValues(alpha: 0.08);
        border = AppColors.coralRed;
        borderWidth = 1.8;
      }
    }

    Widget? trailing;
    if (!isChecked && isSelected) {
      trailing = Container(
        width: 24,
        height: 24,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.lightBlue,
        ),
        child: const Icon(
          Icons.check_rounded,
          size: 15,
          color: AppColors.white,
        ),
      );
    } else if (isChecked && isBestAnswer) {
      trailing = Container(
        width: 24,
        height: 24,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.darkBlue,
        ),
        child: const Icon(
          Icons.check_rounded,
          size: 15,
          color: AppColors.white,
        ),
      );
    } else if (isChecked && isSelected && !isBestAnswer) {
      trailing = Container(
        width: 24,
        height: 24,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.coralRed,
        ),
        child: const Icon(
          Icons.close_rounded,
          size: 15,
          color: AppColors.white,
        ),
      );
    }

    return Semantics(
      button: onTap != null,
      selected: isSelected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: borderWidth),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: const TextStyle(
                      fontFamily: TourTypography.sansFamily,
                      fontSize: 14.2,
                      height: 1.28,
                      color: AppColors.nearBlackText,
                    ),
                    children: [
                      TextSpan(
                        text: '$letter. ',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                        text: text,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
              if (isChecked && (isBestAnswer || isSelected)) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isBestAnswer
                        ? AppColors.darkBlue
                        : AppColors.coralRed,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    isBestAnswer
                        ? (isSelected ? 'Best · Yours' : 'Best answer')
                        : 'Your choice',
                    style: const TextStyle(
                      fontFamily: TourTypography.sansFamily,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppColors.white,
                    ),
                  ),
                ),
              ],
              if (trailing != null) ...[const SizedBox(width: 8), trailing],
            ],
          ),
        ),
      ),
    );
  }
}

class _PoppingReactionCard extends StatelessWidget {
  const _PoppingReactionCard({
    required this.stepKey,
    required this.isCorrect,
    required this.useMale,
    required this.headline,
    required this.justification,
    this.keyTakeaway,
  });

  final String stepKey;
  final bool isCorrect;
  final bool useMale;
  final String headline;
  final String justification;
  final String? keyTakeaway;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey<String>(stepKey),
      tween: Tween(begin: 0.78, end: 1.0),
      duration: const Duration(milliseconds: 420),
      curve: Curves.elasticOut,
      builder: (context, scale, child) {
        return Opacity(
          opacity: ((scale - 0.78) / 0.22).clamp(0.0, 1.0),
          child: Transform.scale(scale: scale, child: child),
        );
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: isCorrect
              ? const Color(0xFFE3F1FC)
              : AppColors.coralRed.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isCorrect
                ? AppColors.lightBlue
                : AppColors.coralRed.withValues(alpha: 0.70),
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: (isCorrect ? AppColors.lightBlue : AppColors.coralRed)
                  .withValues(alpha: 0.14),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            EmotionalAvatar(
              emotion: isCorrect ? AvatarEmotion.happy : AvatarEmotion.sad,
              useMale: useMale,
              size: 52,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    headline,
                    style: TextStyle(
                      fontFamily: TourTypography.sansFamily,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: isCorrect
                          ? AppColors.darkBlue
                          : AppColors.coralRed,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    justification,
                    style: const TextStyle(
                      fontFamily: TourTypography.sansFamily,
                      fontSize: 12.5,
                      height: 1.36,
                      color: AppColors.nearBlackText,
                    ),
                  ),
                  if (keyTakeaway != null && keyTakeaway!.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      'Takeaway: $keyTakeaway',
                      style: const TextStyle(
                        fontFamily: TourTypography.sansFamily,
                        fontSize: 11.8,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                        color: AppColors.darkBlue,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gmail Smart-Compose style editable field: displays inline ghost suggestion
/// when empty; swiping right (or pressing Tab / Right Arrow on keyboard or
/// tapping the Swipe badge) smoothly accepts the ghost text into editable ink.
class _GmailSwipeSuggestionField extends StatefulWidget {
  const _GmailSwipeSuggestionField({
    required this.controller,
    required this.suggestionText,
    required this.maxLines,
    required this.onChanged,
    required this.onAccepted,
    this.hasError = false,
  });

  final TextEditingController controller;
  final String suggestionText;
  final int maxLines;
  final ValueChanged<String> onChanged;
  final VoidCallback onAccepted;
  final bool hasError;

  @override
  State<_GmailSwipeSuggestionField> createState() =>
      _GmailSwipeSuggestionFieldState();
}

class _GmailSwipeSuggestionFieldState
    extends State<_GmailSwipeSuggestionField> {
  final FocusNode _focusNode = FocusNode();
  double _dragDx = 0.0;
  bool _justAccepted = false;

  static const double _acceptThreshold = 46.0;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _acceptSuggestion() {
    widget.controller.value = TextEditingValue(
      text: widget.suggestionText,
      selection: TextSelection.collapsed(offset: widget.suggestionText.length),
    );
    widget.onChanged(widget.suggestionText);
    widget.onAccepted();
    setState(() {
      _dragDx = 0.0;
      _justAccepted = true;
    });
    Future<void>.delayed(const Duration(milliseconds: 1100), () {
      if (mounted) {
        setState(() => _justAccepted = false);
      }
    });
  }

  KeyEventResult _handleKeyEvent(FocusNode _, KeyEvent event) {
    if (event is KeyDownEvent &&
        widget.controller.text.isEmpty &&
        (event.logicalKey == LogicalKeyboardKey.tab ||
            event.logicalKey == LogicalKeyboardKey.arrowRight)) {
      _acceptSuggestion();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final isEmpty = widget.controller.text.isEmpty;
        final dragRatio = (_dragDx / _acceptThreshold).clamp(0.0, 1.0);
        final willAccept = _dragDx >= _acceptThreshold;

        final borderColor = widget.hasError
            ? AppColors.coralRed
            : willAccept
            ? const Color(0xFF1B7A4B)
            : _focusNode.hasFocus
            ? AppColors.darkBlue
            : const Color(0xFFBFC8D8);

        return ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFE),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: borderColor,
                width: (_focusNode.hasFocus || willAccept) ? 1.6 : 1.0,
              ),
            ),
            child: Stack(
              children: [
                if (isEmpty && dragRatio > 0.02)
                  Positioned.fill(
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: dragRatio,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              (willAccept
                                      ? const Color(0xFF1B7A4B)
                                      : AppColors.lightBlue)
                                  .withValues(alpha: 0.14),
                              (willAccept
                                      ? const Color(0xFF1B7A4B)
                                      : AppColors.lightBlue)
                                  .withValues(alpha: 0.05),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: isEmpty ? () => _focusNode.requestFocus() : null,
                  onHorizontalDragUpdate: isEmpty
                      ? (details) {
                          setState(() {
                            _dragDx = (_dragDx + details.delta.dx).clamp(
                              0.0,
                              84.0,
                            );
                          });
                        }
                      : null,
                  onHorizontalDragEnd: isEmpty
                      ? (details) {
                          final velocity = details.primaryVelocity ?? 0.0;
                          if (_dragDx >= _acceptThreshold || velocity > 220) {
                            _acceptSuggestion();
                          } else {
                            setState(() => _dragDx = 0.0);
                          }
                        }
                      : null,
                  onHorizontalDragCancel: isEmpty
                      ? () => setState(() => _dragDx = 0.0)
                      : null,
                  child: isEmpty
                      ? Stack(
                          children: [
                            Positioned.fill(
                              child: Focus(
                                onKeyEvent: _handleKeyEvent,
                                child: TextField(
                                  controller: widget.controller,
                                  focusNode: _focusNode,
                                  maxLines: null,
                                  onChanged: widget.onChanged,
                                  style: const TextStyle(
                                    fontFamily: TourTypography.sansFamily,
                                    fontSize: 13.0,
                                    height: 1.36,
                                    color: AppColors.nearBlackText,
                                  ),
                                  decoration: const InputDecoration(
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: widget.maxLines * 19.0 + 18.0,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                child: Transform.translate(
                                  offset: Offset(_dragDx * 0.22, 0),
                                  child: Text.rich(
                                    TextSpan(
                                      style: TextStyle(
                                        fontFamily: TourTypography.sansFamily,
                                        fontSize: 13.0,
                                        height: 1.36,
                                        color: willAccept
                                            ? const Color(0xFF144D31)
                                            : const Color(0xFF8390A6),
                                      ),
                                      children: [
                                        TextSpan(
                                          text: '${widget.suggestionText}  ',
                                        ),
                                        WidgetSpan(
                                          alignment:
                                              PlaceholderAlignment.middle,
                                          child: GestureDetector(
                                            onTap: _acceptSuggestion,
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 140,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 7,
                                                    vertical: 2.5,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: willAccept
                                                    ? const Color(0xFFD7F2E3)
                                                    : const Color(0xFFE4E9F2),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                border: Border.all(
                                                  color: willAccept
                                                      ? const Color(0xFF56B985)
                                                      : const Color(0xFFCAD4E4),
                                                ),
                                              ),
                                              child: Text(
                                                willAccept
                                                    ? 'Accept ✓'
                                                    : 'Swipe →',
                                                style: TextStyle(
                                                  fontFamily:
                                                      TourTypography.sansFamily,
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w600,
                                                  height: 1.15,
                                                  color: willAccept
                                                      ? const Color(0xFF144D31)
                                                      : const Color(0xFF4F5D78),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      : Focus(
                          onKeyEvent: _handleKeyEvent,
                          child: TextField(
                            controller: widget.controller,
                            focusNode: _focusNode,
                            minLines: widget.maxLines,
                            maxLines: null,
                            onChanged: widget.onChanged,
                            style: const TextStyle(
                              fontFamily: TourTypography.sansFamily,
                              fontSize: 13.0,
                              height: 1.36,
                              color: AppColors.nearBlackText,
                            ),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                            ),
                          ),
                        ),
                ),

                if (!isEmpty && _justAccepted)
                  Positioned(
                    right: 8,
                    bottom: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE3F4EC),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_rounded,
                            size: 12,
                            color: Color(0xFF1B7A4B),
                          ),
                          SizedBox(width: 3),
                          Text(
                            'Accepted',
                            style: TextStyle(
                              fontFamily: TourTypography.sansFamily,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF144D31),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ActionBuilderStepCard extends StatelessWidget {
  const _ActionBuilderStepCard({
    required this.stepLabel,
    required this.title,
    required this.isDone,
    required this.child,
  });

  final String stepLabel;
  final String title;
  final bool isDone;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDone
              ? AppColors.lightBlue.withValues(alpha: 0.65)
              : const Color(0xFFDCE5F4),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.nearBlackText.withValues(alpha: 0.045),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        stepLabel.toUpperCase(),
                        maxLines: 1,
                        style: const TextStyle(
                          fontFamily: TourTypography.sansFamily,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                          color: AppColors.lightBlue,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 5),
                        child: Text(
                          '·',
                          style: TextStyle(
                            fontFamily: TourTypography.sansFamily,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF9FB0CF),
                          ),
                        ),
                      ),
                      Text(
                        title,
                        maxLines: 1,
                        style: const TextStyle(
                          fontFamily: TourTypography.sansFamily,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.nearBlackText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

class _ReviewPlanRow extends StatelessWidget {
  const _ReviewPlanRow({
    required this.icon,
    required this.title,
    required this.body,
    this.onEdit,
  });

  final IconData icon;
  final String title;
  final String body;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.coralRed.withValues(alpha: 0.14),
          ),
          child: Icon(icon, size: 20, color: AppColors.coralRed),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontFamily: TourTypography.sansFamily,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.nearBlackText,
                      ),
                    ),
                  ),
                  if (onEdit != null)
                    GestureDetector(
                      onTap: onEdit,
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.edit_outlined,
                            size: 14,
                            color: AppColors.darkBlue,
                          ),
                          SizedBox(width: 3),
                          Text(
                            'Edit',
                            style: TextStyle(
                              fontFamily: TourTypography.sansFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.darkBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                body,
                style: const TextStyle(
                  fontFamily: TourTypography.sansFamily,
                  fontSize: 13.8,
                  height: 1.38,
                  color: AppColors.nearBlackText,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PressableResourceTile extends StatefulWidget {
  const _PressableResourceTile({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  State<_PressableResourceTile> createState() => _PressableResourceTileState();
}

class _PressableResourceTileState extends State<_PressableResourceTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _pressed ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 85),
      curve: Curves.easeOutCubic,
      child: Listener(
        onPointerDown: (_) => setState(() => _pressed = true),
        onPointerUp: (_) => setState(() => _pressed = false),
        onPointerCancel: (_) => setState(() => _pressed = false),
        child: GestureDetector(onTap: widget.onTap, child: widget.child),
      ),
    );
  }
}
