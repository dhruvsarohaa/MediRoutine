import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/api/ai_api.dart';
import '../../core/api/api_client.dart';
import '../../core/platform/haptics.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/motion.dart';
import '../../core/widgets/pill_button.dart';
import '../../core/widgets/sheet_scaffold.dart';
import '../../models/voice_interaction.dart';
import '../../store/app_store.dart';
import '../diet/diet_sheet.dart';
import 'agent/agent_tools.dart';
import 'agent/voice_agent.dart';
import 'voice_assistant_controller.dart';
import 'voice_platform.dart';

Future<void> showVoiceAssistant(
  BuildContext context, {
  VoiceAssistantController? controller,
}) => showIosSheet<void>(
  context,
  (_) => VoiceAssistantSheet(controller: controller),
);

const _suggested = [
  'Can I take Paracetamol with Metformin?',
  'Are Jan Aushadhi generic medicines safe?',
  'What should I do if I missed my morning BP dose?',
  'How do I file a cashless insurance claim?',
  'What should I eat to avoid acid reflux with my pills?',
];

/// `VoiceHealthAssistantView` (Views/VoiceHealthAssistantView.swift): chat history, suggested
/// questions, a typed fallback and the mic button. The answers come from the backend proxy.
///
/// ⚕️ (medical review) The model gives general information only (its prompt forbids diagnosis and
/// doses) but its answers are not clinically reviewed. The sheet says so under the welcome text.
class VoiceAssistantSheet extends StatefulWidget {
  const VoiceAssistantSheet({super.key, this.controller});

  /// Tests inject a controller with fake microphone, speaker and API.
  final VoiceAssistantController? controller;

  @override
  State<VoiceAssistantSheet> createState() => _VoiceAssistantSheetState();
}

class _VoiceAssistantSheetState extends State<VoiceAssistantSheet> {
  late final VoiceAssistantController _c;
  late final bool _ownsController;
  final _input = TextEditingController();
  final _scroll = ScrollController();
  int _shownCount = -1;

  @override
  void initState() {
    super.initState();
    final store = context.read<AppStore>();
    _ownsController = widget.controller == null;
    final api = AiApi(context.read<ApiClient>());
    final tools = AgentTools(store);
    _c =
        widget.controller ??
        VoiceAssistantController(
          api: api,
          recorder: RecordPackageRecorder(),
          speaker: FlutterTtsSpeaker(),
          language: store.currentLanguage,
          onInteraction: store.addVoiceInteraction,
          // The assistant can look up and change the app's data (changes are confirmed first).
          agent: VoiceAgent(api: api, tools: tools, confirm: _confirm),
          userName: () => store.userName,
          onFinished: () {
            if (!mounted) return;
            // It opened a screen for the user: get out of the way.
            if (tools.openSheet == 'diet') {
              tools.openSheet = null;
              final nav = Navigator.of(context);
              nav.maybePop().then((_) {
                if (nav.mounted) showDietPlan(nav.context);
              });
            } else if (tools.openedScreen) {
              Navigator.of(context).maybePop();
            }
          },
        );
    _c.addListener(_onChange);
  }

  /// "Mark Paracetamol (08:00 AM) as taken?" with Yes / No; dismissing counts as No.
  Future<bool> _confirm(String question) async {
    if (!mounted) return false;
    final p = Palette.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm'),
        content: Text(question, key: const Key('agent-confirm-text')),
        actions: [
          PillButton(
            key: const Key('agent-confirm-no'),
            label: 'No',
            foreground: p.text,
            background: p.card,
            onTap: () => Navigator.pop(ctx, false),
          ),
          PillButton(
            key: const Key('agent-confirm-yes'),
            label: 'Yes',
            foreground: Colors.white,
            background: AppColors.cyberCyan,
            onTap: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _c.removeListener(_onChange);
    _c.cancel();
    if (_ownsController) _c.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String? get _status {
    switch (_c.state) {
      case VoiceState.idle:
        return _c.notice;
      case VoiceState.listening:
        return _c.transcript.isEmpty
            ? 'Listening to your voice... Speak clearly'
            : _c.transcript;
      case VoiceState.transcribing:
        return 'Understanding your question...';
      case VoiceState.thinking:
        return 'Thinking...';
      case VoiceState.speaking:
        return 'Speaking... tap the mic to stop';
      case VoiceState.failed:
        return _c.errorMessage;
    }
  }

  void _submitTyped() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _c.ask(text);
    _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    _c.language = store.currentLanguage;
    final p = Palette.of(context);
    final items = [...store.voiceInteractions]
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    if (items.length != _shownCount) {
      _shownCount = items.length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    }
    final status = _status;
    final failed = _c.state == VoiceState.failed;

    return IosSheetScaffold(
      title: 'Ask by Voice',
      leading: SheetPillButton(
        key: const Key('voice-close'),
        label: 'Close',
        color: AppColors.quantumPurple,
        weight: FontWeight.w600,
        onTap: () => Navigator.of(context).pop(),
      ),
      child: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.only(bottom: 20),
              children: [
                _welcome(p),
                const SizedBox(height: 8),
                _suggestions(p),
                const SizedBox(height: 16),
                for (final item in items)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: _Bubble(
                      key: Key('voice-bubble-${item.id}'),
                      interaction: item,
                    ),
                  ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: p.isDark
                  ? Colors.black.withValues(alpha: 0.4)
                  : Colors.white,
              border: Border(
                top: BorderSide(color: p.secondary.withValues(alpha: 0.2)),
              ),
            ),
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_c.isListening) _Waveform(active: Motion.of(context)),
                if (status != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Text(
                      status,
                      key: const Key('voice-status'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: failed
                            ? AppColors.primaryRed
                            : AppColors.quantumPurple,
                      ),
                    ),
                  ),
                _inputRow(p),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _welcome(Palette p) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
    child: Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.quantumPurple.withValues(alpha: 0.18),
          ),
          child: const Icon(
            Icons.graphic_eq,
            size: 26,
            color: AppColors.quantumPurple,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'MediRoutine Voice AI',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: p.text,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Ask any question about your medicines, diet or insurance. Answers are general information only, not medical advice. Ask your doctor or pharmacist before changing any medicine.',
          key: const Key('voice-welcome'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: p.secondary),
        ),
      ],
    ),
  );

  Widget _suggestions(Palette p) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text(
          'FREQUENT VOICE QUESTIONS',
          style: mono(10, FontWeight.bold, p.secondary),
        ),
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: 36,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: _suggested.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) => GestureDetector(
            key: Key('voice-chip-$i'),
            onTap: () => _c.ask(_suggested[i]),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: p.secondary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(100),
                border: Border.all(
                  color: AppColors.quantumPurple.withValues(alpha: 0.3),
                  width: 0.8,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.mic,
                    size: 12,
                    color: AppColors.quantumPurple,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _suggested[i],
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: p.text,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _inputRow(Palette p) {
    final listening = _c.isListening;
    final micColor = listening ? AppColors.primaryRed : AppColors.quantumPurple;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: liquidGlassDecoration(
                radius: 12,
                elevation: 1,
                dark: p.isDark,
              ),
              child: Row(
                children: [
                  Icon(Icons.keyboard_outlined, color: p.secondary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const Key('voice-input'),
                      controller: _input,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _submitTyped(),
                      style: TextStyle(fontSize: 13, color: p.text),
                      decoration: InputDecoration(
                        hintText: 'Or type your medical question...',
                        hintStyle: TextStyle(
                          color: p.secondary.withValues(alpha: 0.5),
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    key: const Key('voice-send'),
                    onTap: _submitTyped,
                    child: const Icon(
                      Icons.send_rounded,
                      size: 20,
                      color: AppColors.quantumPurple,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            key: const Key('voice-mic'),
            onTap: () {
              Haptics.medium();
              _c.toggleListening();
            },
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: micColor,
                boxShadow: [
                  BoxShadow(
                    color: micColor.withValues(alpha: 0.4),
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(
                listening ? Icons.stop : Icons.mic,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 18 bars that move while listening (the Swift view randomises heights between 10 and 42).
class _Waveform extends StatefulWidget {
  const _Waveform({required this.active});

  final bool active;

  @override
  State<_Waveform> createState() => _WaveformState();
}

class _WaveformState extends State<_Waveform>
    with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _anim.repeat();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    key: const Key('voice-waveform'),
    height: 48,
    child: AnimatedBuilder(
      animation: _anim,
      builder: (_, _) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 18; i++)
            Container(
              width: 4,
              height:
                  10 +
                  32 *
                      (0.5 +
                          0.5 * math.sin(_anim.value * 2 * math.pi + i * 0.7)),
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppColors.quantumPurple, AppColors.cyberCyan],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// `VoiceInteractionBubbleView` (VoiceHealthAssistantView.swift:243-317).
class _Bubble extends StatelessWidget {
  const _Bubble({super.key, required this.interaction});

  final VoiceHealthInteraction interaction;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final i = interaction;
    final accent = i.isEmergencyWarning
        ? AppColors.primaryRed
        : AppColors.cyberCyan;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.8,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.quantumPurple,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    i.userQuestion,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.mic,
                  size: 12,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: liquidGlassDecoration(
            radius: 16,
            elevation: 2,
            dark: p.isDark,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.add_circle, size: 14, color: accent),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      'MediRoutine AI',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: p.text,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (i.isSample) ...[
                    _chip('SAMPLE', AppColors.alertOrange),
                    const SizedBox(width: 6),
                  ],
                  Flexible(child: _chip(i.category, accent)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                i.spokenAnswer,
                style: TextStyle(fontSize: 13, height: 1.35, color: p.text),
              ),
              if (i.actionSuggestion != null) ...[
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.subdirectory_arrow_right,
                      size: 14,
                      color: AppColors.neonGreen,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        'Action: ${i.actionSuggestion}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppColors.neonGreen,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _chip(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(100),
    ),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: mono(9, FontWeight.bold, color),
    ),
  );
}
