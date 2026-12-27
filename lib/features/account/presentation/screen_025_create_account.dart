import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/tour_tokens.dart';
import '../../onboarding/intake/audio/intake_audio_service.dart';
import '../../onboarding/intake/data/intake_state.dart';
import '../data/account_state.dart';
import '../widgets/account_form_widgets.dart';

/// Screen 025 — Create Account.
///
/// Collects First Name, Last Name, Phone Number, Email, and Password (hidden by
/// default with show/hide control). Validates inline, shows loading state and
/// plays a confirmation tone on success before opening Screen 026, or links to
/// Screen 031 ("Already have an account? Sign in").
class Screen025CreateAccount extends ConsumerStatefulWidget {
  const Screen025CreateAccount({super.key});

  @override
  ConsumerState<Screen025CreateAccount> createState() =>
      _Screen025CreateAccountState();
}

class _Screen025CreateAccountState
    extends ConsumerState<Screen025CreateAccount> {
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String _countryCode = '+91';
  String? _firstNameErr;
  String? _lastNameErr;
  String? _phoneErr;
  String? _emailErr;
  String? _passwordErr;
  String? _submitBannerError;

  @override
  void initState() {
    super.initState();
    final draft = ref.read(accountOnboardingProvider);
    _firstNameController.text = draft.firstName;
    _lastNameController.text = draft.lastName;
    _phoneController.text = draft.phoneNumber;
    _emailController.text = draft.email;
    _passwordController.text = draft.password;
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final first = _firstNameController.text.trim();
    final last = _lastNameController.text.trim();
    final phone = _phoneController.text.trim();
    final email = _emailController.text.trim();
    final pass = _passwordController.text;

    final phoneDigits = phone.replaceAll(RegExp(r'\D'), '');

    final fErr = first.isEmpty ? 'Enter first name' : null;
    final lErr = last.isEmpty ? 'Enter last name' : null;
    final pErr = phoneDigits.length != 10
        ? 'Enter a 10-digit phone number'
        : null;
    final eErr = (!email.contains('@') || !email.contains('.'))
        ? 'Enter valid email'
        : null;
    final pwErr = pass.length < 6 ? 'Min 6 characters' : null;

    setState(() {
      _firstNameErr = fErr;
      _lastNameErr = lErr;
      _phoneErr = pErr;
      _emailErr = eErr;
      _passwordErr = pwErr;
      _submitBannerError =
          (fErr != null ||
              lErr != null ||
              pErr != null ||
              eErr != null ||
              pwErr != null)
          ? 'Please fix the highlighted fields before continuing.'
          : null;
    });

    if (_submitBannerError != null) return;

    setState(() => _isSubmitting = true);
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;

    ref
        .read(accountOnboardingProvider.notifier)
        .submitRegistration(
          firstName: first,
          lastName: last,
          phoneNumber: '$_countryCode $phoneDigits',
          email: email,
          password: pass,
        );

    final isMuted = ref.read(intakeMutedProvider);
    (ref.read(intakeAudioProvider)..setMuted(isMuted)).playApplyConfirmation();
    HapticFeedback.lightImpact();

    setState(() => _isSubmitting = false);
    context.push('/onboarding/screen-026');
  }

  @override
  Widget build(BuildContext context) {
    return AccountScaffold(
      progressFraction: 0.20,
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/onboarding/screen-010');
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Create Account',
            style: TextStyle(
              fontFamily: TourTypography.sansFamily,
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: Color(0xFF142447),
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Save your progress and unlock personalized tools.',
            style: TextStyle(
              fontFamily: TourTypography.sansFamily,
              fontSize: 13.8,
              color: Color(0xFF4F6286),
            ),
          ),
          const SizedBox(height: 14),

          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_submitBannerError != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.coralRed.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.coralRed.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            size: 18,
                            color: AppColors.coralRed,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _submitBannerError!,
                              style: const TextStyle(
                                fontFamily: TourTypography.sansFamily,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.coralRed,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  AccountTextField(
                    label: 'First Name',
                    controller: _firstNameController,
                    hintText: 'Aarav',
                    prefixIcon: Icons.person_outline_rounded,
                    errorText: _firstNameErr,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) {
                      if (_firstNameErr != null) {
                        setState(() => _firstNameErr = null);
                      }
                    },
                  ),
                  const SizedBox(height: 12),

                  AccountTextField(
                    label: 'Last Name',
                    controller: _lastNameController,
                    hintText: 'Sharma',
                    prefixIcon: Icons.badge_outlined,
                    errorText: _lastNameErr,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) {
                      if (_lastNameErr != null) {
                        setState(() => _lastNameErr = null);
                      }
                    },
                  ),
                  const SizedBox(height: 12),

                  const Text(
                    'Phone Number',
                    style: TextStyle(
                      fontFamily: TourTypography.sansFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF142447),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 92,
                        child: DropdownButtonFormField<String>(
                          initialValue: _countryCode,
                          isExpanded: true,
                          icon: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: Color(0xFF4F6286),
                          ),
                          style: const TextStyle(
                            fontFamily: TourTypography.sansFamily,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF142447),
                          ),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: TourColors.white,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: Color(0xFFD5DFEF),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: Color(0xFFD5DFEF),
                              ),
                            ),
                          ),
                          items: const ['+01', '+91', '+44', '+61', '+65']
                              .map(
                                (code) => DropdownMenuItem<String>(
                                  value: code,
                                  child: Text(code),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _countryCode = v);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                          onChanged: (_) {
                            if (_phoneErr != null) {
                              setState(() => _phoneErr = null);
                            }
                          },
                          style: const TextStyle(
                            fontFamily: TourTypography.sansFamily,
                            fontSize: 14,
                            color: Color(0xFF142447),
                          ),
                          decoration: InputDecoration(
                            hintText: '10-digit number',
                            hintStyle: const TextStyle(
                              fontFamily: TourTypography.sansFamily,
                              fontSize: 13.5,
                              color: Color(0xFF8A96AC),
                            ),
                            prefixIcon: const Icon(
                              Icons.phone_outlined,
                              size: 19,
                              color: Color(0xFF5D6E8E),
                            ),
                            filled: true,
                            fillColor: TourColors.white,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: _phoneErr != null
                                    ? AppColors.coralRed
                                    : const Color(0xFFD5DFEF),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: _phoneErr != null
                                    ? AppColors.coralRed
                                    : const Color(0xFFD5DFEF),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: Color(0xFF214296),
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_phoneErr != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      _phoneErr!,
                      style: const TextStyle(
                        fontFamily: TourTypography.sansFamily,
                        fontSize: 11.5,
                        color: AppColors.coralRed,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),

                  AccountTextField(
                    label: 'Email',
                    controller: _emailController,
                    hintText: 'you@example.com',
                    prefixIcon: Icons.mail_outline_rounded,
                    keyboardType: TextInputType.emailAddress,
                    errorText: _emailErr,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) {
                      if (_emailErr != null) setState(() => _emailErr = null);
                    },
                  ),
                  const SizedBox(height: 12),

                  AccountTextField(
                    label: 'Password',
                    controller: _passwordController,
                    hintText: 'At least 6 characters',
                    prefixIcon: Icons.lock_outline_rounded,
                    obscureText: _obscurePassword,
                    errorText: _passwordErr,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 19,
                        color: const Color(0xFF5D6E8E),
                      ),
                    ),
                    onChanged: (_) {
                      if (_passwordErr != null) {
                        setState(() => _passwordErr = null);
                      }
                    },
                  ),
                  const SizedBox(height: 18),

                  AccountPrimaryButton(
                    label: 'Continue',
                    isLoading: _isSubmitting,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: 10),

                  Center(
                    child: TextButton(
                      onPressed: () => context.push('/onboarding/screen-031'),
                      child: const Text.rich(
                        TextSpan(
                          style: TextStyle(
                            fontFamily: TourTypography.sansFamily,
                            fontSize: 13.5,
                            color: Color(0xFF4F6286),
                          ),
                          children: [
                            TextSpan(text: 'Already have an account? '),
                            TextSpan(
                              text: 'Sign in',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF214296),
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
