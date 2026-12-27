import 'package:flutter_riverpod/flutter_riverpod.dart';

/// ConfiCircle user roles selectable on Screen 027.
enum ProfileRole {
  workingProfessional('Working Professional'),
  entrepreneur('Entrepreneur'),
  businessOwner('Business Owner'),
  collegeStudent('College Student'),
  researchScholar('Research Scholar');

  const ProfileRole(this.label);
  final String label;
}

/// Persisted registration, verification, and onboarding profile draft shared
/// across Screens 024–031.
class AccountOnboardingState {
  const AccountOnboardingState({
    this.firstName = '',
    this.lastName = '',
    this.phoneNumber = '',
    this.email = '',
    this.password = '',
    this.smsCode = '123456',
    this.emailCode = '654321',
    this.phoneVerified = false,
    this.emailVerified = false,
    this.selectedRoles = const <ProfileRole>{},
    this.primaryFocusRole,
    this.age = '',
    this.city = '',
    this.stateRegion = '',
    this.country = '',
    this.gender = '',
    this.wpYearsExperience = '',
    this.wpCompanyName = '',
    this.businessNature = '',
    this.businessYears = '',
    this.studentProgramLevel = '',
    this.studentDepartment = '',
    this.studentCurrentYear = '',
    this.scholarSubjectArea = '',
    this.scholarResearchTopic = '',
    this.postAuthRedirectPath = '/onboarding/screen-010',
  });

  final String firstName;
  final String lastName;
  final String phoneNumber;
  final String email;
  final String password;

  final String smsCode;
  final String emailCode;
  final bool phoneVerified;
  final bool emailVerified;

  final Set<ProfileRole> selectedRoles;
  final ProfileRole? primaryFocusRole;

  final String age;
  final String city;
  final String stateRegion;
  final String country;
  final String gender;

  final String wpYearsExperience;
  final String wpCompanyName;
  final String businessNature;
  final String businessYears;
  final String studentProgramLevel;
  final String studentDepartment;
  final String studentCurrentYear;
  final String scholarSubjectArea;
  final String scholarResearchTopic;

  final String postAuthRedirectPath;

  bool get bothContactsVerified => phoneVerified && emailVerified;

  bool get hasBusinessRole =>
      selectedRoles.contains(ProfileRole.entrepreneur) ||
      selectedRoles.contains(ProfileRole.businessOwner);

  String get maskedPhone {
    final trimmed = phoneNumber.trim();
    if (trimmed.length <= 4) return trimmed.isEmpty ? 'Not set' : trimmed;
    final tail = trimmed.substring(trimmed.length - 4);
    final prefix = trimmed.startsWith('+') ? '${trimmed.substring(0, 3)} ' : '';
    return '$prefix••••••$tail';
  }

  String get maskedEmail {
    final trimmed = email.trim();
    final at = trimmed.indexOf('@');
    if (at <= 0) return trimmed.isEmpty ? 'Not set' : trimmed;
    final local = trimmed.substring(0, at);
    final domain = trimmed.substring(at);
    final visible = local.length <= 1 ? local : local.substring(0, 2);
    return '$visible•••$domain';
  }

  AccountOnboardingState copyWith({
    String? firstName,
    String? lastName,
    String? phoneNumber,
    String? email,
    String? password,
    String? smsCode,
    String? emailCode,
    bool? phoneVerified,
    bool? emailVerified,
    Set<ProfileRole>? selectedRoles,
    ProfileRole? primaryFocusRole,
    bool clearPrimaryFocusRole = false,
    String? age,
    String? city,
    String? stateRegion,
    String? country,
    String? gender,
    String? wpYearsExperience,
    String? wpCompanyName,
    String? businessNature,
    String? businessYears,
    String? studentProgramLevel,
    String? studentDepartment,
    String? studentCurrentYear,
    String? scholarSubjectArea,
    String? scholarResearchTopic,
    String? postAuthRedirectPath,
  }) {
    return AccountOnboardingState(
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      email: email ?? this.email,
      password: password ?? this.password,
      smsCode: smsCode ?? this.smsCode,
      emailCode: emailCode ?? this.emailCode,
      phoneVerified: phoneVerified ?? this.phoneVerified,
      emailVerified: emailVerified ?? this.emailVerified,
      selectedRoles: selectedRoles ?? this.selectedRoles,
      primaryFocusRole: clearPrimaryFocusRole
          ? null
          : (primaryFocusRole ?? this.primaryFocusRole),
      age: age ?? this.age,
      city: city ?? this.city,
      stateRegion: stateRegion ?? this.stateRegion,
      country: country ?? this.country,
      gender: gender ?? this.gender,
      wpYearsExperience: wpYearsExperience ?? this.wpYearsExperience,
      wpCompanyName: wpCompanyName ?? this.wpCompanyName,
      businessNature: businessNature ?? this.businessNature,
      businessYears: businessYears ?? this.businessYears,
      studentProgramLevel: studentProgramLevel ?? this.studentProgramLevel,
      studentDepartment: studentDepartment ?? this.studentDepartment,
      studentCurrentYear: studentCurrentYear ?? this.studentCurrentYear,
      scholarSubjectArea: scholarSubjectArea ?? this.scholarSubjectArea,
      scholarResearchTopic: scholarResearchTopic ?? this.scholarResearchTopic,
      postAuthRedirectPath: postAuthRedirectPath ?? this.postAuthRedirectPath,
    );
  }
}

class AccountOnboardingNotifier extends Notifier<AccountOnboardingState> {
  int _otpCycle = 0;

  @override
  AccountOnboardingState build() => const AccountOnboardingState();

  void setPostAuthRedirect(String path) {
    state = state.copyWith(postAuthRedirectPath: path);
  }

  void submitRegistration({
    required String firstName,
    required String lastName,
    required String phoneNumber,
    required String email,
    required String password,
  }) {
    final phoneChanged = phoneNumber.trim() != state.phoneNumber.trim();
    final emailChanged = email.trim() != state.email.trim();
    state = state.copyWith(
      firstName: firstName.trim(),
      lastName: lastName.trim(),
      phoneNumber: phoneNumber.trim(),
      email: email.trim(),
      password: password,
      phoneVerified: phoneChanged ? false : state.phoneVerified,
      emailVerified: emailChanged ? false : state.emailVerified,
    );
  }

  void updatePhone(String newPhone) {
    final trimmed = newPhone.trim();
    if (trimmed == state.phoneNumber) return;
    _otpCycle++;
    final nextCode = (123456 + _otpCycle * 111).toString().padLeft(6, '0');
    state = state.copyWith(
      phoneNumber: trimmed,
      phoneVerified: false,
      smsCode: nextCode.substring(0, 6),
    );
  }

  void updateEmail(String newEmail) {
    final trimmed = newEmail.trim();
    if (trimmed == state.email) return;
    _otpCycle++;
    final nextCode = (654321 - _otpCycle * 111).abs().toString().padLeft(
      6,
      '0',
    );
    state = state.copyWith(
      email: trimmed,
      emailVerified: false,
      emailCode: nextCode.substring(0, 6),
    );
  }

  void resendSmsCode() {
    _otpCycle++;
    final nextCode = (123456 + _otpCycle * 137).toString().padLeft(6, '0');
    state = state.copyWith(
      smsCode: nextCode.substring(0, 6),
      phoneVerified: false,
    );
  }

  void resendEmailCode() {
    _otpCycle++;
    final nextCode = (654321 - _otpCycle * 137).abs().toString().padLeft(
      6,
      '0',
    );
    state = state.copyWith(
      emailCode: nextCode.substring(0, 6),
      emailVerified: false,
    );
  }

  bool verifySmsCode(String input) {
    if (input.trim() != state.smsCode) return false;
    state = state.copyWith(phoneVerified: true);
    return true;
  }

  bool verifyEmailCode(String input) {
    if (input.trim() != state.emailCode) return false;
    state = state.copyWith(emailVerified: true);
    return true;
  }

  void toggleRole(ProfileRole role) {
    final next = Set<ProfileRole>.from(state.selectedRoles);
    if (!next.remove(role)) {
      next.add(role);
    }
    final keepPrimary =
        next.length >= 2 &&
        state.primaryFocusRole != null &&
        next.contains(state.primaryFocusRole);
    state = state.copyWith(
      selectedRoles: next,
      primaryFocusRole: keepPrimary ? state.primaryFocusRole : null,
      clearPrimaryFocusRole: !keepPrimary,
    );
  }

  void setPrimaryFocusRole(ProfileRole? role) {
    state = state.copyWith(
      primaryFocusRole: role,
      clearPrimaryFocusRole: role == null,
    );
  }

  void updateDetails({
    String? age,
    String? city,
    String? stateRegion,
    String? country,
    String? gender,
    String? wpYearsExperience,
    String? wpCompanyName,
    String? businessNature,
    String? businessYears,
    String? studentProgramLevel,
    String? studentDepartment,
    String? studentCurrentYear,
    String? scholarSubjectArea,
    String? scholarResearchTopic,
  }) {
    state = state.copyWith(
      age: age,
      city: city,
      stateRegion: stateRegion,
      country: country,
      gender: gender,
      wpYearsExperience: wpYearsExperience,
      wpCompanyName: wpCompanyName,
      businessNature: businessNature,
      businessYears: businessYears,
      studentProgramLevel: studentProgramLevel,
      studentDepartment: studentDepartment,
      studentCurrentYear: studentCurrentYear,
      scholarSubjectArea: scholarSubjectArea,
      scholarResearchTopic: scholarResearchTopic,
    );
  }

  void resetAll() {
    state = const AccountOnboardingState();
  }
}

final accountOnboardingProvider =
    NotifierProvider<AccountOnboardingNotifier, AccountOnboardingState>(
      AccountOnboardingNotifier.new,
    );
