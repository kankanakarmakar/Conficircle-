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

/// Screen 026 — Verify your phone and email.
///
/// Displays masked phone and email verification sections with separate status
/// badges and checkmarks, resend code, inline contact correction (retaining the
/// other contact's status), code validation errors beside each field, and an
/// enabled Continue CTA (-> Screen 027) once both are verified.
class Screen026VerifyContacts extends ConsumerStatefulWidget {
  const Screen026VerifyContacts({super.key});

  @override
  ConsumerState<Screen026VerifyContacts> createState() =>
      _Screen026VerifyContactsState();
}

class _Screen026VerifyContactsState
    extends ConsumerState<Screen026VerifyContacts> {
  final _smsController = TextEditingController();
  final _emailCodeController = TextEditingController();
  final _editPhoneController = TextEditingController();
  final _editEmailController = TextEditingController();

  bool _editingPhone = false;
  bool _editingEmail = false;
  String? _smsErr;
  String? _emailErr;
  String? _phoneEditErr;
  String? _emailEditErr;
  String? _smsInfo;
  String? _emailInfo;

  @override
  void dispose() {
    _smsController.dispose();
    _emailCodeController.dispose();
    _editPhoneController.dispose();
    _editEmailController.dispose();
    super.dispose();
  }

  void _maybePlayAllVerifiedChime(bool wasBothVerified) {
    final nowBoth = ref.read(accountOnboardingProvider).bothContactsVerified;
    if (!wasBothVerified && nowBoth) {
      final isMuted = ref.read(intakeMutedProvider);
      (ref.read(
        intakeAudioProvider,
      )..setMuted(isMuted)).playApplyConfirmation();
      HapticFeedback.lightImpact();
    }
  }

  void _verifyPhone() {
    final wasBoth = ref.read(accountOnboardingProvider).bothContactsVerified;
    final ok = ref
        .read(accountOnboardingProvider.notifier)
        .verifySmsCode(_smsController.text);
    if (!ok) {
      final expected = ref.read(accountOnboardingProvider).smsCode;
      setState(() => _smsErr = 'Incorrect SMS code (demo: $expected)');
      return;
    }
    setState(() {
      _smsErr = null;
      _smsInfo = null;
    });
    _maybePlayAllVerifiedChime(wasBoth);
  }

  void _verifyEmail() {
    final wasBoth = ref.read(accountOnboardingProvider).bothContactsVerified;
    final ok = ref
        .read(accountOnboardingProvider.notifier)
        .verifyEmailCode(_emailCodeController.text);
    if (!ok) {
      final expected = ref.read(accountOnboardingProvider).emailCode;
      setState(() => _emailErr = 'Incorrect email code (demo: $expected)');
      return;
    }
    setState(() {
      _emailErr = null;
      _emailInfo = null;
    });
    _maybePlayAllVerifiedChime(wasBoth);
  }

  void _saveEditedPhone() {
    final raw = _editPhoneController.text.trim();
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 8) {
      setState(() => _phoneEditErr = 'Enter valid phone number');
      return;
    }
    ref.read(accountOnboardingProvider.notifier).updatePhone(raw);
    final code = ref.read(accountOnboardingProvider).smsCode;
    setState(() {
      _editingPhone = false;
      _phoneEditErr = null;
      _smsController.clear();
      _smsErr = null;
      _smsInfo = 'New SMS code sent (demo: $code)';
    });
  }

  void _saveEditedEmail() {
    final raw = _editEmailController.text.trim();
    if (!raw.contains('@') || !raw.contains('.')) {
      setState(() => _emailEditErr = 'Enter valid email address');
      return;
    }
    ref.read(accountOnboardingProvider.notifier).updateEmail(raw);
    final code = ref.read(accountOnboardingProvider).emailCode;
    setState(() {
      _editingEmail = false;
      _emailEditErr = null;
      _emailCodeController.clear();
      _emailErr = null;
      _emailInfo = 'New email code sent (demo: $code)';
    });
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountOnboardingProvider);
    final bothVerified = account.bothContactsVerified;

    return AccountScaffold(
      progressFraction: 0.36,
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/onboarding/screen-025');
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Verify your phone\nand email',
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
          const Text(
            'Enter the 6-digit verification codes sent to your phone and email.',
            style: TextStyle(
              fontFamily: TourTypography.sansFamily,
              fontSize: 13.5,
              height: 1.36,
              color: Color(0xFF4F6286),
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
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: TourColors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFDCE5F4)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'Account details',
                              style: TextStyle(
                                fontFamily: TourTypography.sansFamily,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF4F6286),
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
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
                                  SizedBox(width: 4),
                                  Text(
                                    'Verified ID',
                                    style: TextStyle(
                                      fontFamily: TourTypography.sansFamily,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF1B7A4B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _maskName(account.firstName, account.lastName),
                          style: const TextStyle(
                            fontFamily: TourTypography.sansFamily,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF142447),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          account.maskedPhone,
                          style: const TextStyle(
                            fontFamily: TourTypography.sansFamily,
                            fontSize: 12.5,
                            color: Color(0xFF4F6286),
                          ),
                        ),
                        Text(
                          account.maskedEmail,
                          style: const TextStyle(
                            fontFamily: TourTypography.sansFamily,
                            fontSize: 12.5,
                            color: Color(0xFF4F6286),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _VerificationContactCard(
                    title: 'Phone verification',
                    maskedValue: account.maskedPhone,
                    verified: account.phoneVerified,
                    demoHintCode: account.smsCode,
                    isEditingContact: _editingPhone,
                    editController: _editPhoneController,
                    editLabel: 'Correct phone number',
                    editHint: '+91 98765 43210',
                    editError: _phoneEditErr,
                    codeController: _smsController,
                    codeError: _smsErr,
                    infoMessage: _smsInfo,
                    onStartEdit: () {
                      _editPhoneController.text = account.phoneNumber;
                      setState(() {
                        _editingPhone = true;
                        _phoneEditErr = null;
                      });
                    },
                    onCancelEdit: () => setState(() => _editingPhone = false),
                    onSaveEdit: _saveEditedPhone,
                    onVerifyCode: _verifyPhone,
                    onResendCode: () {
                      ref
                          .read(accountOnboardingProvider.notifier)
                          .resendSmsCode();
                      final code = ref.read(accountOnboardingProvider).smsCode;
                      setState(() {
                        _smsErr = null;
                        _smsInfo = 'SMS code resent (demo: $code)';
                      });
                    },
                    onCodeChanged: (_) {
                      if (_smsErr != null) setState(() => _smsErr = null);
                    },
                  ),
                  const SizedBox(height: 12),

                  _VerificationContactCard(
                    title: 'Email verification',
                    maskedValue: account.maskedEmail,
                    verified: account.emailVerified,
                    demoHintCode: account.emailCode,
                    isEditingContact: _editingEmail,
                    editController: _editEmailController,
                    editLabel: 'Correct email address',
                    editHint: 'you@example.com',
                    editError: _emailEditErr,
                    codeController: _emailCodeController,
                    codeError: _emailErr,
                    infoMessage: _emailInfo,
                    onStartEdit: () {
                      _editEmailController.text = account.email;
                      setState(() {
                        _editingEmail = true;
                        _emailEditErr = null;
                      });
                    },
                    onCancelEdit: () => setState(() => _editingEmail = false),
                    onSaveEdit: _saveEditedEmail,
                    onVerifyCode: _verifyEmail,
                    onResendCode: () {
                      ref
                          .read(accountOnboardingProvider.notifier)
                          .resendEmailCode();
                      final code = ref
                          .read(accountOnboardingProvider)
                          .emailCode;
                      setState(() {
                        _emailErr = null;
                        _emailInfo = 'Email code resent (demo: $code)';
                      });
                    },
                    onCodeChanged: (_) {
                      if (_emailErr != null) setState(() => _emailErr = null);
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          AccountPrimaryButton(
            label: 'Continue',
            isEnabled: bothVerified,
            onPressed: () => context.push('/onboarding/screen-027'),
          ),
        ],
      ),
    );
  }
}

class _VerificationContactCard extends StatelessWidget {
  const _VerificationContactCard({
    required this.title,
    required this.maskedValue,
    required this.verified,
    required this.demoHintCode,
    required this.isEditingContact,
    required this.editController,
    required this.editLabel,
    required this.editHint,
    required this.editError,
    required this.codeController,
    required this.codeError,
    required this.infoMessage,
    required this.onStartEdit,
    required this.onCancelEdit,
    required this.onSaveEdit,
    required this.onVerifyCode,
    required this.onResendCode,
    required this.onCodeChanged,
  });

  final String title;
  final String maskedValue;
  final bool verified;
  final String demoHintCode;
  final bool isEditingContact;
  final TextEditingController editController;
  final String editLabel;
  final String editHint;
  final String? editError;
  final TextEditingController codeController;
  final String? codeError;
  final String? infoMessage;
  final VoidCallback onStartEdit;
  final VoidCallback onCancelEdit;
  final VoidCallback onSaveEdit;
  final VoidCallback onVerifyCode;
  final VoidCallback onResendCode;
  final ValueChanged<String> onCodeChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: TourColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: verified
              ? const Color(0xFF8FD4B2)
              : (codeError != null
                    ? AppColors.coralRed.withValues(alpha: 0.7)
                    : const Color(0xFFDCE5F4)),
          width: verified ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF142447).withValues(alpha: 0.05),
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: TourTypography.sansFamily,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF142447),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      maskedValue,
                      style: const TextStyle(
                        fontFamily: TourTypography.sansFamily,
                        fontSize: 13,
                        color: Color(0xFF4F6286),
                      ),
                    ),
                  ],
                ),
              ),
              if (verified)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE3F4EC),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        size: 15,
                        color: Color(0xFF1B7A4B),
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Verified',
                        style: TextStyle(
                          fontFamily: TourTypography.sansFamily,
                          fontSize: 11.2,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF144D31),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF3FB),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Pending',
                    style: TextStyle(
                      fontFamily: TourTypography.sansFamily,
                      fontSize: 11.2,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF214296),
                    ),
                  ),
                ),
              const SizedBox(width: 6),
              if (!isEditingContact)
                TextButton(
                  onPressed: onStartEdit,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 28),
                  ),
                  child: const Text(
                    'Edit',
                    style: TextStyle(
                      fontFamily: TourTypography.sansFamily,
                      fontSize: 12.2,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF214296),
                    ),
                  ),
                ),
            ],
          ),

          if (isEditingContact) ...[
            const SizedBox(height: 10),
            AccountTextField(
              label: editLabel,
              controller: editController,
              hintText: editHint,
              errorText: editError,
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: onCancelEdit,
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF214296),
                    foregroundColor: TourColors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  onPressed: onSaveEdit,
                  child: const Text('Save & Send Code'),
                ),
              ],
            ),
          ] else if (!verified) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: _OtpSixBoxField(
                    controller: codeController,
                    hasError: codeError != null,
                    onChanged: onCodeChanged,
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF152447),
                      foregroundColor: TourColors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onVerifyCode,
                    child: const Text('Verify'),
                  ),
                ),
              ],
            ),
            if (codeError != null) ...[
              const SizedBox(height: 6),
              Text(
                codeError!,
                style: const TextStyle(
                  fontFamily: TourTypography.sansFamily,
                  fontSize: 11.8,
                  fontWeight: FontWeight.w600,
                  color: AppColors.coralRed,
                ),
              ),
            ],
            if (infoMessage != null) ...[
              const SizedBox(height: 6),
              Text(
                infoMessage!,
                style: const TextStyle(
                  fontFamily: TourTypography.sansFamily,
                  fontSize: 11.8,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF214296),
                ),
              ),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onResendCode,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  minimumSize: const Size(0, 28),
                ),
                child: const Text(
                  'Resend code',
                  style: TextStyle(
                    fontFamily: TourTypography.sansFamily,
                    fontSize: 12.2,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF214296),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _maskName(String first, String last) {
  String maskPart(String part) {
    final trimmed = part.trim();
    if (trimmed.isEmpty) return '';
    return '${trimmed[0]}•••';
  }

  final f = maskPart(first);
  final l = maskPart(last);
  if (f.isEmpty && l.isEmpty) return 'M••• M•••';
  if (l.isEmpty) return f;
  if (f.isEmpty) return l;
  return '$f $l';
}

class _OtpSixBoxField extends StatefulWidget {
  const _OtpSixBoxField({
    required this.controller,
    required this.hasError,
    required this.onChanged,
  });

  final TextEditingController controller;
  final bool hasError;
  final ValueChanged<String> onChanged;

  @override
  State<_OtpSixBoxField> createState() => _OtpSixBoxFieldState();
}

class _OtpSixBoxFieldState extends State<_OtpSixBoxField> {
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _focusNode.requestFocus(),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: Listenable.merge([widget.controller, _focusNode]),
            builder: (context, _) {
              final text = widget.controller.text;
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(6, (index) {
                  final hasChar = index < text.length;
                  final isCurrent =
                      _focusNode.hasFocus && index == text.length.clamp(0, 5);
                  return Expanded(
                    child: Container(
                      height: 44,
                      margin: EdgeInsets.only(right: index == 5 ? 0 : 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFE),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: widget.hasError
                              ? AppColors.coralRed
                              : isCurrent
                              ? const Color(0xFF214296)
                              : const Color(0xFFD0DCEF),
                          width: isCurrent ? 1.5 : 1.0,
                        ),
                      ),
                      child: Text(
                        hasChar ? text[index] : '',
                        style: const TextStyle(
                          fontFamily: TourTypography.sansFamily,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF142447),
                        ),
                      ),
                    ),
                  );
                }),
              );
            },
          ),
          Opacity(
            opacity: 0.0,
            child: TextField(
              controller: widget.controller,
              focusNode: _focusNode,
              keyboardType: TextInputType.number,
              maxLength: 6,
              onChanged: widget.onChanged,
              decoration: const InputDecoration(
                counterText: '',
                border: InputBorder.none,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
