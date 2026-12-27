import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/tour_tokens.dart';
import '../data/account_state.dart';
import '../widgets/account_form_widgets.dart';

/// Screen 028 — A few more details.
///
/// Collects shared Age, Location (City, State, Country), optional Gender once,
/// plus dynamic role-specific sections for every role selected on Screen 027.
/// Validates required fields on Next and brings the first failing field into
/// view automatically.
class Screen028MoreDetails extends ConsumerStatefulWidget {
  const Screen028MoreDetails({super.key});

  @override
  ConsumerState<Screen028MoreDetails> createState() =>
      _Screen028MoreDetailsState();
}

class _Screen028MoreDetailsState extends ConsumerState<Screen028MoreDetails> {
  final _ageCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _countryCtrl = TextEditingController();

  final _wpYearsCtrl = TextEditingController();
  final _wpCompanyCtrl = TextEditingController();
  final _bizNatureCtrl = TextEditingController();
  final _bizYearsCtrl = TextEditingController();
  final _studentDeptCtrl = TextEditingController();
  final _studentYearCtrl = TextEditingController();
  final _scholarSubjectCtrl = TextEditingController();
  final _scholarTopicCtrl = TextEditingController();

  final _ageKey = GlobalKey();
  final _cityKey = GlobalKey();
  final _stateKey = GlobalKey();
  final _countryKey = GlobalKey();
  final _wpYearsKey = GlobalKey();
  final _bizNatureKey = GlobalKey();
  final _bizYearsKey = GlobalKey();
  final _studentLevelKey = GlobalKey();
  final _studentDeptKey = GlobalKey();
  final _studentYearKey = GlobalKey();
  final _scholarSubjectKey = GlobalKey();

  String? _ageErr;
  String? _cityErr;
  String? _stateErr;
  String? _countryErr;
  String? _wpYearsErr;
  String? _bizNatureErr;
  String? _bizYearsErr;
  String? _studentLevelErr;
  String? _studentDeptErr;
  String? _studentYearErr;
  String? _scholarSubjectErr;

  @override
  void initState() {
    super.initState();
    final a = ref.read(accountOnboardingProvider);
    _ageCtrl.text = a.age;
    _cityCtrl.text = a.city;
    _stateCtrl.text = a.stateRegion;
    _countryCtrl.text = a.country;
    _wpYearsCtrl.text = a.wpYearsExperience;
    _wpCompanyCtrl.text = a.wpCompanyName;
    _bizNatureCtrl.text = a.businessNature;
    _bizYearsCtrl.text = a.businessYears;
    _studentDeptCtrl.text = a.studentDepartment;
    _studentYearCtrl.text = a.studentCurrentYear;
    _scholarSubjectCtrl.text = a.scholarSubjectArea;
    _scholarTopicCtrl.text = a.scholarResearchTopic;
  }

  @override
  void dispose() {
    _ageCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _countryCtrl.dispose();
    _wpYearsCtrl.dispose();
    _wpCompanyCtrl.dispose();
    _bizNatureCtrl.dispose();
    _bizYearsCtrl.dispose();
    _studentDeptCtrl.dispose();
    _studentYearCtrl.dispose();
    _scholarSubjectCtrl.dispose();
    _scholarTopicCtrl.dispose();
    super.dispose();
  }

  void _syncToProvider() {
    ref
        .read(accountOnboardingProvider.notifier)
        .updateDetails(
          age: _ageCtrl.text,
          city: _cityCtrl.text,
          stateRegion: _stateCtrl.text,
          country: _countryCtrl.text,
          wpYearsExperience: _wpYearsCtrl.text,
          wpCompanyName: _wpCompanyCtrl.text,
          businessNature: _bizNatureCtrl.text,
          businessYears: _bizYearsCtrl.text,
          studentDepartment: _studentDeptCtrl.text,
          studentCurrentYear: _studentYearCtrl.text,
          scholarSubjectArea: _scholarSubjectCtrl.text,
          scholarResearchTopic: _scholarTopicCtrl.text,
        );
  }

  void _validateAndNext() {
    _syncToProvider();
    final a = ref.read(accountOnboardingProvider);
    final roles = a.selectedRoles;

    GlobalKey? firstInvalidKey;
    void markFirst(GlobalKey k) => firstInvalidKey ??= k;

    final ageNum = int.tryParse(_ageCtrl.text.trim());
    String? ageErr;
    if (ageNum == null || ageNum < 13 || ageNum > 120) {
      ageErr = 'Enter age (13–120)';
      markFirst(_ageKey);
    }

    String? cityErr;
    if (_cityCtrl.text.trim().isEmpty) {
      cityErr = 'Enter city';
      markFirst(_cityKey);
    }

    String? stateErr;
    if (_stateCtrl.text.trim().isEmpty) {
      stateErr = 'Enter state';
      markFirst(_stateKey);
    }

    String? countryErr;
    if (_countryCtrl.text.trim().isEmpty) {
      countryErr = 'Enter country';
      markFirst(_countryKey);
    }

    String? wpYearsErr;
    if (roles.contains(ProfileRole.workingProfessional)) {
      final y = num.tryParse(_wpYearsCtrl.text.trim());
      if (y == null || y < 0) {
        wpYearsErr = 'Enter years';
        markFirst(_wpYearsKey);
      }
    }

    String? bizNatureErr;
    String? bizYearsErr;
    if (a.hasBusinessRole) {
      if (_bizNatureCtrl.text.trim().isEmpty) {
        bizNatureErr = 'Enter nature of business';
        markFirst(_bizNatureKey);
      }
      final by = num.tryParse(_bizYearsCtrl.text.trim());
      if (by == null || by < 0) {
        bizYearsErr = 'Enter years';
        markFirst(_bizYearsKey);
      }
    }

    String? stuLevelErr;
    String? stuDeptErr;
    String? stuYearErr;
    if (roles.contains(ProfileRole.collegeStudent)) {
      if (a.studentProgramLevel.isEmpty) {
        stuLevelErr = 'Select UG or PG';
        markFirst(_studentLevelKey);
      }
      if (_studentDeptCtrl.text.trim().isEmpty) {
        stuDeptErr = 'Enter department';
        markFirst(_studentDeptKey);
      }
      if (_studentYearCtrl.text.trim().isEmpty) {
        stuYearErr = 'Enter current year';
        markFirst(_studentYearKey);
      }
    }

    String? scholarSubErr;
    if (roles.contains(ProfileRole.researchScholar)) {
      if (_scholarSubjectCtrl.text.trim().isEmpty) {
        scholarSubErr = 'Enter subject area';
        markFirst(_scholarSubjectKey);
      }
    }

    setState(() {
      _ageErr = ageErr;
      _cityErr = cityErr;
      _stateErr = stateErr;
      _countryErr = countryErr;
      _wpYearsErr = wpYearsErr;
      _bizNatureErr = bizNatureErr;
      _bizYearsErr = bizYearsErr;
      _studentLevelErr = stuLevelErr;
      _studentDeptErr = stuDeptErr;
      _studentYearErr = stuYearErr;
      _scholarSubjectErr = scholarSubErr;
    });

    if (firstInvalidKey != null) {
      final ctx = firstInvalidKey!.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: 0.15,
        );
      }
      return;
    }

    context.push('/onboarding/screen-029');
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountOnboardingProvider);
    final roles = account.selectedRoles;

    return AccountScaffold(
      progressFraction: 0.72,
      onBack: () {
        _syncToProvider();
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/onboarding/screen-027');
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'A few more details',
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
            'Helps us match scenarios and examples to your everyday context.',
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _DetailsSectionHeader(title: 'General details'),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: KeyedSubtree(
                          key: _ageKey,
                          child: AccountTextField(
                            label: 'Age',
                            controller: _ageCtrl,
                            hintText: '26',
                            keyboardType: TextInputType.number,
                            errorText: _ageErr,
                            onChanged: (v) {
                              ref
                                  .read(accountOnboardingProvider.notifier)
                                  .updateDetails(age: v);
                              if (_ageErr != null) {
                                setState(() => _ageErr = null);
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _AccountDropdownField(
                          label: 'Gender (optional)',
                          hintText: 'Select gender',
                          value: const [
                            'Male',
                            'Female',
                            'Non-binary',
                            'Prefer not to say',
                          ].contains(account.gender)
                              ? account.gender
                              : null,
                          items: const [
                            'Male',
                            'Female',
                            'Non-binary',
                            'Prefer not to say',
                          ],
                          onChanged: (v) {
                            ref
                                .read(accountOnboardingProvider.notifier)
                                .updateDetails(gender: v ?? '');
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: KeyedSubtree(
                          key: _stateKey,
                          child: _AccountDropdownField(
                            label: 'State',
                            hintText: 'Select state',
                            value: _indianStates.contains(_stateCtrl.text)
                                ? _stateCtrl.text
                                : null,
                            items: _indianStates,
                            errorText: _stateErr,
                            onChanged: (v) {
                              final nextState = v ?? '';
                              _stateCtrl.text = nextState;
                              ref
                                  .read(accountOnboardingProvider.notifier)
                                  .updateDetails(
                                    stateRegion: nextState,
                                    country: 'India',
                                  );
                              if (_stateErr != null) {
                                setState(() => _stateErr = null);
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: KeyedSubtree(
                          key: _countryKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Country',
                                style: TextStyle(
                                  fontFamily: TourTypography.sansFamily,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF142447),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                height: 48,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEEF3FB),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFD5DFEF),
                                  ),
                                ),
                                child: const Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'India',
                                    style: TextStyle(
                                      fontFamily: TourTypography.sansFamily,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF142447),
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
                  const SizedBox(height: 12),

                  KeyedSubtree(
                    key: _cityKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'City',
                          style: TextStyle(
                            fontFamily: TourTypography.sansFamily,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF142447),
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _cityCtrl,
                          onChanged: (v) {
                            _countryCtrl.text = 'India';
                            ref
                                .read(accountOnboardingProvider.notifier)
                                .updateDetails(city: v, country: 'India');
                            if (_cityErr != null) {
                              setState(() => _cityErr = null);
                            }
                          },
                          style: const TextStyle(
                            fontFamily: TourTypography.sansFamily,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF142447),
                          ),
                          decoration: InputDecoration(
                            hintText: 'Select or type city',
                            hintStyle: const TextStyle(
                              fontFamily: TourTypography.sansFamily,
                              fontSize: 13.5,
                              color: Color(0xFF8A96AC),
                            ),
                            filled: true,
                            fillColor: TourColors.white,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            suffixIcon: PopupMenuButton<String>(
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: Color(0xFF4F6286),
                              ),
                              onSelected: (city) {
                                _cityCtrl.text = city;
                                _countryCtrl.text = 'India';
                                ref
                                    .read(accountOnboardingProvider.notifier)
                                    .updateDetails(city: city, country: 'India');
                                if (_cityErr != null) {
                                  setState(() => _cityErr = null);
                                }
                              },
                              itemBuilder: (_) => _indianCities
                                  .map(
                                    (c) => PopupMenuItem<String>(
                                      value: c,
                                      child: Text(c),
                                    ),
                                  )
                                  .toList(),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: _cityErr != null
                                    ? AppColors.coralRed
                                    : const Color(0xFFD5DFEF),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: _cityErr != null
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
                        if (_cityErr != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            _cityErr!,
                            style: const TextStyle(
                              fontFamily: TourTypography.sansFamily,
                              fontSize: 11.5,
                              color: AppColors.coralRed,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  if (roles.contains(ProfileRole.workingProfessional)) ...[
                    const SizedBox(height: 18),
                    const _DetailsSectionHeader(title: 'Working Professional'),
                    const SizedBox(height: 10),
                    KeyedSubtree(
                      key: _wpYearsKey,
                      child: AccountTextField(
                        label: 'Years of experience',
                        controller: _wpYearsCtrl,
                        hintText: '4',
                        keyboardType: TextInputType.number,
                        errorText: _wpYearsErr,
                        onChanged: (v) {
                          ref
                              .read(accountOnboardingProvider.notifier)
                              .updateDetails(wpYearsExperience: v);
                          if (_wpYearsErr != null) {
                            setState(() => _wpYearsErr = null);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    AccountTextField(
                      label: 'Company name',
                      optionalTag: true,
                      controller: _wpCompanyCtrl,
                      hintText: 'Acme Technologies',
                      onChanged: (v) => ref
                          .read(accountOnboardingProvider.notifier)
                          .updateDetails(wpCompanyName: v),
                    ),
                  ],

                  if (account.hasBusinessRole) ...[
                    const SizedBox(height: 18),
                    _DetailsSectionHeader(
                      title:
                          roles.contains(ProfileRole.entrepreneur) &&
                              roles.contains(ProfileRole.businessOwner)
                          ? 'Entrepreneur & Business Owner'
                          : (roles.contains(ProfileRole.entrepreneur)
                                ? 'Entrepreneur'
                                : 'Business Owner'),
                    ),
                    const SizedBox(height: 10),
                    KeyedSubtree(
                      key: _bizNatureKey,
                      child: AccountTextField(
                        label: 'Nature of business',
                        controller: _bizNatureCtrl,
                        hintText: 'SaaS consulting / Retail studio',
                        errorText: _bizNatureErr,
                        onChanged: (v) {
                          ref
                              .read(accountOnboardingProvider.notifier)
                              .updateDetails(businessNature: v);
                          if (_bizNatureErr != null) {
                            setState(() => _bizNatureErr = null);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    KeyedSubtree(
                      key: _bizYearsKey,
                      child: AccountTextField(
                        label: 'Years running it',
                        controller: _bizYearsCtrl,
                        hintText: '3',
                        keyboardType: TextInputType.number,
                        errorText: _bizYearsErr,
                        onChanged: (v) {
                          ref
                              .read(accountOnboardingProvider.notifier)
                              .updateDetails(businessYears: v);
                          if (_bizYearsErr != null) {
                            setState(() => _bizYearsErr = null);
                          }
                        },
                      ),
                    ),
                  ],

                  if (roles.contains(ProfileRole.collegeStudent)) ...[
                    const SizedBox(height: 18),
                    const _DetailsSectionHeader(title: 'College Student'),
                    const SizedBox(height: 10),
                    KeyedSubtree(
                      key: _studentLevelKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'Program level',
                                style: TextStyle(
                                  fontFamily: TourTypography.sansFamily,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF142447),
                                ),
                              ),
                              if (_studentLevelErr != null) ...[
                                const Spacer(),
                                Text(
                                  _studentLevelErr!,
                                  style: const TextStyle(
                                    fontFamily: TourTypography.sansFamily,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.coralRed,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              for (final lvl in const ['UG', 'PG']) ...[
                                if (lvl == 'PG') const SizedBox(width: 10),
                                Expanded(
                                  child: ChoiceChip(
                                    label: Center(child: Text(lvl)),
                                    selected:
                                        account.studentProgramLevel == lvl,
                                    selectedColor: const Color(0xFF214296),
                                    backgroundColor: TourColors.white,
                                    labelStyle: TextStyle(
                                      fontFamily: TourTypography.sansFamily,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: account.studentProgramLevel == lvl
                                          ? TourColors.white
                                          : const Color(0xFF142447),
                                    ),
                                    onSelected: (_) {
                                      ref
                                          .read(
                                            accountOnboardingProvider.notifier,
                                          )
                                          .updateDetails(
                                            studentProgramLevel: lvl,
                                          );
                                      setState(() => _studentLevelErr = null);
                                    },
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    KeyedSubtree(
                      key: _studentDeptKey,
                      child: AccountTextField(
                        label: 'Department',
                        controller: _studentDeptCtrl,
                        hintText: 'Computer Science',
                        errorText: _studentDeptErr,
                        onChanged: (v) {
                          ref
                              .read(accountOnboardingProvider.notifier)
                              .updateDetails(studentDepartment: v);
                          if (_studentDeptErr != null) {
                            setState(() => _studentDeptErr = null);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    KeyedSubtree(
                      key: _studentYearKey,
                      child: AccountTextField(
                        label: 'Current year',
                        controller: _studentYearCtrl,
                        hintText: '3rd year',
                        errorText: _studentYearErr,
                        onChanged: (v) {
                          ref
                              .read(accountOnboardingProvider.notifier)
                              .updateDetails(studentCurrentYear: v);
                          if (_studentYearErr != null) {
                            setState(() => _studentYearErr = null);
                          }
                        },
                      ),
                    ),
                  ],

                  if (roles.contains(ProfileRole.researchScholar)) ...[
                    const SizedBox(height: 18),
                    const _DetailsSectionHeader(title: 'Research Scholar'),
                    const SizedBox(height: 10),
                    KeyedSubtree(
                      key: _scholarSubjectKey,
                      child: AccountTextField(
                        label: 'Subject area',
                        controller: _scholarSubjectCtrl,
                        hintText: 'Behavioral Economics',
                        errorText: _scholarSubjectErr,
                        onChanged: (v) {
                          ref
                              .read(accountOnboardingProvider.notifier)
                              .updateDetails(scholarSubjectArea: v);
                          if (_scholarSubjectErr != null) {
                            setState(() => _scholarSubjectErr = null);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    AccountTextField(
                      label: 'Exact research topic',
                      optionalTag: true,
                      controller: _scholarTopicCtrl,
                      hintText: 'Decision framing under uncertainty',
                      onChanged: (v) => ref
                          .read(accountOnboardingProvider.notifier)
                          .updateDetails(scholarResearchTopic: v),
                    ),
                  ],
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          AccountPrimaryButton(label: 'Next', onPressed: _validateAndNext),
        ],
      ),
    );
  }
}

class _DetailsSectionHeader extends StatelessWidget {
  const _DetailsSectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title.toUpperCase(),
      style: const TextStyle(
        fontFamily: TourTypography.sansFamily,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
        color: Color(0xFF214296),
      ),
    );
  }
}

const List<String> _indianStates = [
  'Andhra Pradesh',
  'Assam',
  'Bihar',
  'Chandigarh',
  'Chhattisgarh',
  'Delhi',
  'Goa',
  'Gujarat',
  'Haryana',
  'Himachal Pradesh',
  'Jharkhand',
  'Karnataka',
  'Kerala',
  'Madhya Pradesh',
  'Maharashtra',
  'Odisha',
  'Punjab',
  'Rajasthan',
  'Tamil Nadu',
  'Telangana',
  'Uttar Pradesh',
  'Uttarakhand',
  'West Bengal',
];

const List<String> _indianCities = [
  'Ahmedabad',
  'Bengaluru',
  'Bhopal',
  'Bhubaneswar',
  'Chandigarh',
  'Chennai',
  'Coimbatore',
  'Dehradun',
  'Guwahati',
  'Hyderabad',
  'Indore',
  'Jaipur',
  'Kanpur',
  'Kochi',
  'Kolkata',
  'Lucknow',
  'Mumbai',
  'Nagpur',
  'New Delhi',
  'Noida',
  'Patna',
  'Pune',
  'Ranchi',
  'Surat',
  'Thiruvananthapuram',
  'Vadodara',
  'Visakhapatnam',
];

class _AccountDropdownField extends StatelessWidget {
  const _AccountDropdownField({
    required this.label,
    required this.hintText,
    required this.value,
    required this.items,
    required this.onChanged,
    this.errorText,
  });

  final String label;
  final String hintText;
  final String? value;
  final List<String> items;
  final ValueChanged<String?> onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null && errorText!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: TourTypography.sansFamily,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF142447),
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: value,
          isExpanded: true,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: Color(0xFF4F6286),
          ),
          hint: Text(
            hintText,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: TourTypography.sansFamily,
              fontSize: 13.5,
              color: Color(0xFF8A96AC),
            ),
          ),
          style: const TextStyle(
            fontFamily: TourTypography.sansFamily,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: Color(0xFF142447),
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: TourColors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: hasError ? AppColors.coralRed : const Color(0xFFD5DFEF),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: hasError ? AppColors.coralRed : const Color(0xFFD5DFEF),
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
          items: items
              .map(
                (item) => DropdownMenuItem<String>(
                  value: item,
                  child: Text(item, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: onChanged,
        ),
        if (hasError) ...[
          const SizedBox(height: 4),
          Text(
            errorText!,
            style: const TextStyle(
              fontFamily: TourTypography.sansFamily,
              fontSize: 11.5,
              color: AppColors.coralRed,
            ),
          ),
        ],
      ],
    );
  }
}
