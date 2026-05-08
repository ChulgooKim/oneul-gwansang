import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/models/user_profile.dart';
import '../../shared/services/user_profile_service.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  DateTime? _birthDate;
  Gender? _gender;
  TimeOfDay? _birthTime;
  bool _saving = false;

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 30, 1, 1),
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  Future<void> _pickBirthTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _birthTime ?? const TimeOfDay(hour: 12, minute: 0),
    );
    if (picked != null) setState(() => _birthTime = picked);
  }

  bool get _canSubmit => _birthDate != null && _gender != null && !_saving;

  Future<void> _submit() async {
    if (!_canSubmit) return;
    setState(() => _saving = true);
    final profile = UserProfile(
      birthDate: _birthDate!,
      gender: _gender!,
      birthTime: _birthTime,
    );
    await ref.read(userProfileServiceProvider).save(profile);
    ref.invalidate(userProfileProvider);
    if (!mounted) return;
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final birthDateLabel = _birthDate == null
        ? '생년월일을 선택해주세요'
        : '${_birthDate!.year}년 ${_birthDate!.month}월 ${_birthDate!.day}일';
    final birthTimeLabel =
        _birthTime == null ? '모름 (선택)' : _birthTime!.format(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 32),
              const Text(
                '당신의 정보를 알려주세요',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                '관상 분석과 맞춤 운세에 사용됩니다',
                style: TextStyle(fontSize: 14, color: Colors.white70),
              ),
              const SizedBox(height: 40),
              _Label('생년월일'),
              const SizedBox(height: 8),
              _OutlinedField(
                onPressed: _pickBirthDate,
                child: Text(birthDateLabel),
              ),
              const SizedBox(height: 24),
              _Label('성별'),
              const SizedBox(height: 8),
              SegmentedButton<Gender>(
                segments: const [
                  ButtonSegment(value: Gender.male, label: Text('남')),
                  ButtonSegment(value: Gender.female, label: Text('여')),
                ],
                selected: _gender == null ? <Gender>{} : {_gender!},
                emptySelectionAllowed: true,
                onSelectionChanged: (s) =>
                    setState(() => _gender = s.isEmpty ? null : s.first),
              ),
              const SizedBox(height: 24),
              _Label('태어난 시간 (사주에 사용)'),
              const SizedBox(height: 8),
              _OutlinedField(
                onPressed: _pickBirthTime,
                child: Text(birthTimeLabel),
              ),
              const Spacer(),
              FilledButton(
                onPressed: _canSubmit ? _submit : null,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('시작하기', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontSize: 14, color: Colors.white70),
    );
  }
}

class _OutlinedField extends StatelessWidget {
  final VoidCallback onPressed;
  final Widget child;
  const _OutlinedField({required this.onPressed, required this.child});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        alignment: Alignment.centerLeft,
      ),
      child: child,
    );
  }
}
