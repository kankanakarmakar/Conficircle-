import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/tour_tokens.dart';
import '../../explore/data/explore_models.dart';
import '../../onboarding/intake/audio/intake_audio_service.dart';
import '../../onboarding/intake/data/intake_state.dart';
import '../data/account_state.dart';
import '../widgets/account_form_widgets.dart';

/// Screen 031 — Sign In.
///
/// Supports Google, Apple, Email & Password, and Phone Number + One-Time
/// Password (OTP). Carries forward any pending destination/action on sign-in.
class Screen031SignIn extends ConsumerStatefulWidget {
  const Screen031SignIn({super.key});

  @override
  ConsumerState<Screen031SignIn> createState() => _Screen031SignInState();
}

class _Screen031SignInState extends ConsumerState<Screen031SignIn> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  bool _usePhoneOtp = false;
  bool _otpSent = false;
  bool _obscurePassword = true;
  bool _isLoading = false;

  String? _emailErr;
  String? _passwordErr;
  String? _phoneErr;
  String? _otpErr;

  static const String _demoOtp = '123456';

  @override
  void initState() {
    super.initState();
    final draft = ref.read(accountOnboardingProvider);
    _emailController.text = draft.email;
    _phoneController.text = draft.phoneNumber;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _completeSignIn() async {
    setState(() => _isLoading = true);
    await Future<void>.delayed(const Duration(milliseconds: 180));
    if (!mounted) return;

    final isMuted = ref.read(intakeMutedProvider);
    (ref.read(intakeAudioProvider)..setMuted(isMuted)).playApplyConfirmation();
    HapticFeedback.lightImpact();

    ref.read(isLoggedInProvider.notifier).logIn();
    ref.read(exploreCatalogCountProvider.notifier).ensureLoggedInBuffer();
    final target = ref.read(accountOnboardingProvider).postAuthRedirectPath;
    setState(() => _isLoading = false);

    if (context.canPop()) {
      context.pop();
    } else {
      context.go(target);
    }
  }

  void _submitEmailSignIn() {
    final email = _emailController.text.trim();
    final pass = _passwordController.text;
    final eErr = (!email.contains('@') || !email.contains('.'))
        ? 'Enter valid email'
        : null;
    final pErr = pass.length < 6 ? 'Min 6 characters' : null;
    setState(() {
      _emailErr = eErr;
      _passwordErr = pErr;
    });
    if (eErr == null && pErr == null) {
      _completeSignIn();
    }
  }

  void _sendOtp() {
    final digits = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 8) {
      setState(() => _phoneErr = 'Enter valid phone');
      return;
    }
    final isMuted = ref.read(intakeMutedProvider);
    (ref.read(intakeAudioProvider)..setMuted(isMuted)).playCheckboxSelect();
    setState(() {
      _phoneErr = null;
      _otpSent = true;
      _otpErr = null;
    });
  }

  void _verifyPhoneOtp() {
    final digits = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 8) {
      setState(() => _phoneErr = 'Enter valid phone');
      return;
    }
    if (_otpController.text.trim() != _demoOtp) {
      setState(() => _otpErr = 'Enter code $_demoOtp');
      return;
    }
    _completeSignIn();
  }

  @override
  Widget build(BuildContext context) {
    return AccountScaffold(
      showProgressBar: false,
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/onboarding/screen-010');
        }
      },
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Sign in',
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
              'Continue where you left off with your ConfiCircle account.',
              style: TextStyle(
                fontFamily: TourTypography.sansFamily,
                fontSize: 13.8,
                color: Color(0xFF4F6286),
              ),
            ),
            const SizedBox(height: 16),

            // Google & Apple sign-in options
            _SocialSignInButton(
              label: 'Continue with Google',
              icon: Icons.g_mobiledata_rounded,
              iconColor: AppColors.coralRed,
              onTap: _completeSignIn,
            ),
            const SizedBox(height: 10),
            _SocialSignInButton(
              label: 'Continue with Apple',
              icon: Icons.apple_rounded,
              iconColor: const Color(0xFF142447),
              onTap: _completeSignIn,
            ),
            const SizedBox(height: 16),

            const Row(
              children: [
                Expanded(child: Divider(color: Color(0xFFD5DFEF))),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'or sign in with',
                    style: TextStyle(
                      fontFamily: TourTypography.sansFamily,
                      fontSize: 12,
                      color: Color(0xFF5D6E8E),
                    ),
                  ),
                ),
                Expanded(child: Divider(color: Color(0xFFD5DFEF))),
              ],
            ),
            const SizedBox(height: 14),

            // Email & Password vs Phone OTP switcher
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFDDE5F4),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _SignInMethodTab(
                      label: 'Email & Password',
                      selected: !_usePhoneOtp,
                      onTap: () => setState(() => _usePhoneOtp = false),
                    ),
                  ),
                  Expanded(
                    child: _SignInMethodTab(
                      label: 'Phone OTP',
                      selected: _usePhoneOtp,
                      onTap: () => setState(() => _usePhoneOtp = true),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (!_usePhoneOtp) ...[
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
                hintText: 'Enter your password',
                prefixIcon: Icons.lock_outline_rounded,
                obscureText: _obscurePassword,
                errorText: _passwordErr,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submitEmailSignIn(),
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
                  if (_passwordErr != null) setState(() => _passwordErr = null);
                },
              ),
              const SizedBox(height: 18),
              AccountPrimaryButton(
                label: 'Sign in',
                isLoading: _isLoading,
                onPressed: _submitEmailSignIn,
              ),
            ] else ...[
              AccountTextField(
                label: 'Phone Number',
                controller: _phoneController,
                hintText: '+91 98765 43210',
                prefixIcon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                errorText: _phoneErr,
                onChanged: (_) {
                  if (_phoneErr != null) setState(() => _phoneErr = null);
                },
              ),
              if (_otpSent) ...[
                const SizedBox(height: 12),
                AccountTextField(
                  label: 'One-Time Password (OTP)',
                  controller: _otpController,
                  hintText: '6-digit SMS code (demo: $_demoOtp)',
                  prefixIcon: Icons.sms_outlined,
                  keyboardType: TextInputType.number,
                  errorText: _otpErr,
                  onChanged: (_) {
                    if (_otpErr != null) setState(() => _otpErr = null);
                  },
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _sendOtp,
                    child: const Text('Resend OTP'),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              AccountPrimaryButton(
                label: _otpSent ? 'Verify & Sign in' : 'Send OTP',
                isLoading: _isLoading,
                onPressed: _otpSent ? _verifyPhoneOtp : _sendOtp,
              ),
            ],
            const SizedBox(height: 12),

            Center(
              child: TextButton(
                onPressed: () =>
                    context.pushReplacement('/onboarding/screen-025'),
                child: const Text(
                  'New to ConfiCircle? Create Account',
                  style: TextStyle(
                    fontFamily: TourTypography.sansFamily,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF214296),
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SocialSignInButton extends StatelessWidget {
  const _SocialSignInButton({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          backgroundColor: TourColors.white,
          foregroundColor: const Color(0xFF142447),
          side: const BorderSide(color: Color(0xFFC8D5EA)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 22, color: iconColor),
        label: Text(
          label,
          style: const TextStyle(
            fontFamily: TourTypography.sansFamily,
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _SignInMethodTab extends StatelessWidget {
  const _SignInMethodTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? TourColors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: TourTypography.sansFamily,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? const Color(0xFF142447) : const Color(0xFF536586),
          ),
        ),
      ),
    );
  }
}
