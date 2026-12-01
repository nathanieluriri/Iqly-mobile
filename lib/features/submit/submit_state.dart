import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart' show immutable;

import '../../core/deadline.dart';
import '../../core/session.dart';
import '../../data/drafts_data.dart';
import '../../data/live/submit_queue.dart';
import '../../data/submit_data.dart';
import '../../data/submit_service.dart';
import '../discover/discover_state.dart' show briefDetailProvider;
import '../drafts/drafts_state.dart';

enum SubmitStep { answer, deliverables, questions, review, sent }

/// Trimmed, as iqly.net counts the title, so spaces never reach a minimum.
int titleLength(Draft draft) => draft.title.trim().length;
int answerLength(Draft draft) => draft.answer.trim().length;

bool titleReady(Draft draft) => titleLength(draft) >= SubmitLimits.titleMin;
bool answerReady(Draft draft) => answerLength(draft) >= SubmitLimits.answerMin;

String deliverableKey(int index) => 'deliverable_${index + 1}';

String deliverableAnswer(Draft draft, int index) =>
    (draft.answers[deliverableKey(index)] ?? const []).firstOrNull ?? '';

int deliverableAnswerLength(Draft draft, int index) =>
    deliverableAnswer(draft, index).trim().length;

bool deliverableAnswerReady(Draft draft, int index) =>
    deliverableAnswerLength(draft, index) >= SubmitLimits.answerMin &&
    deliverableAnswerLength(draft, index) <= SubmitLimits.answerMax;

String deliverableText(Draft draft, List<String> deliverables) => [
  for (final (index, prompt) in deliverables.indexed)
    '$prompt\n${deliverableAnswer(draft, index).trim()}',
].join('\n\n');

String submissionTitle(String title) {
  const prefix = 'Response to ';
  return '$prefix${title.length > 120 - prefix.length ? title.substring(0, 120 - prefix.length) : title}';
}

extension SubmitStepNavigation on SubmitStep {
  bool get goesBack =>
      this == SubmitStep.deliverables ||
      this == SubmitStep.questions ||
      this == SubmitStep.review;
}

/// "4 more characters" (34:24, after Continue) and "4 more characters to
/// go" (313:13631, while writing).
String moreCharacters(int missing) =>
    '$missing more ${missing == 1 ? 'character' : 'characters'}';
String moreCharactersToGo(int missing) => '${moreCharacters(missing)} to go';

bool answered(Draft draft, SurveyQuestion question) =>
    (draft.answers[question.id] ?? const []).any((a) => a.trim().isNotEmpty);

/// The first question still without an answer, or null.
int? firstUnanswered(SubmitForm form, Draft draft) {
  for (final (i, q) in form.questions.indexed) {
    if (!answered(draft, q)) return i;
  }
  return null;
}

/// What a file refused on its own upload says under the files; null for a
/// refusal a tap on the row may get past.
String? uploadError(UploadRefused refused, AttachmentFile file) =>
    switch (refused.problem) {
      UploadProblem.fileType => '${file.name} is not a file this brief takes.',
      UploadProblem.tooLarge =>
        '${file.name} exceeds ${SubmitLimits.fileBytes ~/ (1024 * 1024)} MB.',
      UploadProblem.limit =>
        'Too many files waiting to send. Send or remove some first.',
      _ => null,
    };

/// "Question 2 needs an answer", from Figma 34:186.
String needsAnswer(int index) => 'Question ${index + 1} needs an answer';

@immutable
class SubmitFlow {
  const SubmitFlow({
    required this.draft,
    this.step = SubmitStep.answer,
    this.deliverableIndex = 0,
    this.files = const [],
    this.fileError,
    this.answerTries = 0,
    this.sending = false,
    this.failed = false,
    this.refusedFile = false,
    this.receipt,
    this.back = false,
    this.restored,
    this.queued = false,
    this.blocked,
  });

  final SubmitStep step;
  final int deliverableIndex;
  final Draft draft;
  final List<Attachment> files;

  /// iqly.net's words for a file it turns away.
  final String? fileError;

  /// Continue tapped with something missing; each try shakes.
  final int answerTries;
  final bool sending;

  /// The last send did not reach the API.
  final bool failed;

  /// The last send was refused for a file the brief does not take, so
  /// trying again as it is cannot work.
  final bool refusedFile;
  final SubmitReceipt? receipt;

  /// The last step change went back.
  final bool back;

  /// When the draft this flow opened on was last saved (313:13650).
  final DateTime? restored;

  /// The send waits on the phone for the network (contract 13.4); the
  /// draft stays until it lands.
  final bool queued;

  /// The API refused the send for good: the brief cannot take it.
  final SubmitBlock? blocked;

  bool get uploading =>
      files.any((f) => f.status == AttachmentStatus.uploading);

  SubmitFlow copyWith({
    SubmitStep? step,
    int? deliverableIndex,
    Draft? draft,
    List<Attachment>? files,
    String? Function()? fileError,
    int? answerTries,
    bool? sending,
    bool? failed,
    bool? refusedFile,
    bool? back,
  }) => SubmitFlow(
    step: step ?? this.step,
    deliverableIndex: deliverableIndex ?? this.deliverableIndex,
    draft: draft ?? this.draft,
    files: files ?? this.files,
    fileError: fileError == null ? this.fileError : fileError(),
    answerTries: answerTries ?? this.answerTries,
    sending: sending ?? this.sending,
    failed: failed ?? this.failed,
    refusedFile: refusedFile ?? this.refusedFile,
    receipt: receipt,
    back: back ?? this.back,
    restored: restored,
    queued: queued,
    blocked: blocked,
  );
}

/// One brief's submit flow: the draft it autosaves, the step, the
/// attachments and the send. It opens on the brief's saved draft at the
/// step that draft reached; the screen builds it once the drafts and the
/// brief's form have loaded.
class SubmitFlowNotifier extends Notifier<SubmitFlow> {
  SubmitFlowNotifier(this.briefId);

  final String briefId;

  DateTime _now() => ref.read(clockProvider)();

  SubmitForm get _form =>
      ref.read(submitOpeningProvider(briefId)).value?.form ??
      const SubmitForm();

  @override
  SubmitFlow build() {
    final saved = ref
        .read(draftsProvider)
        .value
        ?.where((d) => d.briefId == briefId)
        .firstOrNull;
    if (saved == null || saved.isEmpty) {
      return SubmitFlow(
        draft: Draft(briefId: briefId, editedAt: _now()),
        step: _form.hasDeliverables
            ? SubmitStep.deliverables
            : SubmitStep.answer,
      );
    }
    if (_form.hasDeliverables && saved.step >= DraftSteps.questions) {
      final questions = saved.step >= DraftSteps.ready && _form.hasQuestions;
      return SubmitFlow(
        draft: saved,
        step: questions ? SubmitStep.questions : SubmitStep.review,
        restored: saved.editedAt,
      );
    }
    final questions = saved.step >= DraftSteps.questions && _form.hasQuestions;
    return SubmitFlow(
      draft: saved,
      step: _form.hasDeliverables
          ? SubmitStep.deliverables
          : questions
          ? SubmitStep.questions
          : SubmitStep.answer,
      restored: saved.editedAt,
    );
  }

  void _save(Draft draft) {
    final reached = _reached(draft);
    final next = draft.copyWith(
      step: math.max(reached, draft.step),
      editedAt: _now(),
    );
    state = state.copyWith(draft: next);
    ref.read(draftsProvider.notifier).save(next);
  }

  int _reached(Draft draft) {
    if (state.step == SubmitStep.answer ||
        state.step == SubmitStep.deliverables) {
      return DraftSteps.answer;
    }
    if (state.step == SubmitStep.review) return DraftSteps.questions;
    return firstUnanswered(_form, draft) == null
        ? DraftSteps.ready
        : DraftSteps.questions;
  }

  void setTitle(String title) => _save(state.draft.copyWith(title: title));

  void setAnswer(String answer) => _save(state.draft.copyWith(answer: answer));

  void setDeliverableAnswer(int index, String answer) {
    final answers = {...state.draft.answers};
    if (answer.isEmpty) {
      answers.remove(deliverableKey(index));
    } else {
      answers[deliverableKey(index)] = [answer];
    }
    _save(state.draft.copyWith(answers: answers));
  }

  bool nextDeliverable() {
    final index = state.deliverableIndex;
    if (!deliverableAnswerReady(state.draft, index)) {
      state = state.copyWith(answerTries: state.answerTries + 1);
      return false;
    }
    final last = index >= _form.deliverables.length - 1;
    state = state.copyWith(
      step: last ? SubmitStep.review : SubmitStep.deliverables,
      deliverableIndex: last ? index : index + 1,
      answerTries: 0,
      back: false,
    );
    _save(state.draft);
    return true;
  }

  void editDeliverable(int index) {
    state = state.copyWith(
      step: SubmitStep.deliverables,
      deliverableIndex: index,
      answerTries: 0,
      back: true,
    );
  }

  void continueToQuestions() {
    state = state.copyWith(step: SubmitStep.questions, back: false);
    _save(state.draft);
  }

  void review() {
    if (!_form.hasDeliverables ||
        _form.deliverables.indexed.any(
          (entry) => !deliverableAnswerReady(state.draft, entry.$1),
        )) {
      state = state.copyWith(answerTries: state.answerTries + 1);
      return;
    }
    state = state.copyWith(step: SubmitStep.review, back: false);
    _save(state.draft);
  }

  /// A single choice keeps the one picked; a multiple choice toggles it.
  void pick(SurveyQuestion question, String option) {
    final given = state.draft.answers[question.id] ?? const <String>[];
    final next = !question.multi
        ? [option]
        : given.contains(option)
        ? [...given.where((o) => o != option)]
        : [...given, option];
    _answer(question, next);
  }

  void type(SurveyQuestion question, String text) =>
      _answer(question, text.isEmpty ? const [] : [text]);

  void _answer(SurveyQuestion question, List<String> given) {
    final answers = {...state.draft.answers};
    if (given.isEmpty) {
      answers.remove(question.id);
    } else {
      answers[question.id] = given;
    }
    _save(state.draft.copyWith(answers: answers));
  }

  /// Takes what fits, as iqly.net does: five files at most, 10 MB each and
  /// 30 MB together, then sends each one up.
  void addFiles(List<AttachmentFile> picked) {
    final files = [...state.files];
    final added = <AttachmentFile>[];
    String? error;
    for (final file in picked) {
      if (files.length >= SubmitLimits.files) {
        error = 'Max ${SubmitLimits.files} files.';
        break;
      }
      if (file.bytes > SubmitLimits.fileBytes) {
        error = '${file.name} exceeds ${SubmitLimits.fileBytes ~/ _mb} MB.';
        continue;
      }
      final total = files.fold(0, (sum, a) => sum + a.file.bytes);
      if (total + file.bytes > SubmitLimits.totalBytes) {
        error = 'Max ${SubmitLimits.totalBytes ~/ _mb} MB in total.';
        continue;
      }
      files.add(Attachment(file));
      added.add(file);
    }
    state = state.copyWith(files: files, fileError: () => error);
    added.forEach(_upload);
  }

  static const _mb = 1024 * 1024;

  /// A failed row tapped: it goes up again.
  void retry(AttachmentFile file) {
    _update(file, (a) => a.copyWith(status: AttachmentStatus.uploading));
    _upload(file);
  }

  /// While `uploads` runs live each file goes up on its own and keeps the
  /// id the send names it by; a refusal that sending again cannot change
  /// says why under the files.
  Future<void> _upload(AttachmentFile file) async {
    final uploads = ref.read(submissionUploadsProvider);
    if (uploads != null) return _uploadAhead(uploads, file);
    final ok = await ref
        .read(attachmentUploaderProvider)
        .upload(
          file,
          (progress) => _update(file, (a) => a.copyWith(progress: progress)),
        );
    if (!ref.mounted) return;
    _update(
      file,
      (a) => a.copyWith(
        status: ok ? AttachmentStatus.done : AttachmentStatus.failed,
        progress: ok ? 1 : 0,
      ),
    );
  }

  Future<void> _uploadAhead(
    SubmissionUploads uploads,
    AttachmentFile file,
  ) async {
    try {
      final upload = await uploads.upload(
        file,
        briefId: briefId,
        onProgress: (progress) =>
            _update(file, (a) => a.copyWith(progress: math.min(progress, .99))),
      );
      if (!ref.mounted) return unawaited(uploads.drop(upload.id));
      if (!state.files.any((a) => identical(a.file, file))) {
        return unawaited(uploads.drop(upload.id));
      }
      _update(
        file,
        (a) => a.copyWith(
          status: AttachmentStatus.done,
          progress: 1,
          uploadId: () => upload.id,
        ),
      );
    } on UploadRefused catch (refused) {
      if (!ref.mounted) return;
      _update(
        file,
        (a) => a.copyWith(
          status: AttachmentStatus.failed,
          progress: 0,
          uploadId: () => null,
        ),
      );
      final error = uploadError(refused, file);
      if (error != null) state = state.copyWith(fileError: () => error);
    } on Object {
      if (!ref.mounted) return;
      _update(
        file,
        (a) => a.copyWith(status: AttachmentStatus.failed, progress: 0),
      );
    }
  }

  void _update(AttachmentFile file, Attachment Function(Attachment) change) {
    if (!ref.mounted) return;
    state = state.copyWith(
      files: [
        for (final a in state.files) identical(a.file, file) ? change(a) : a,
      ],
    );
  }

  void removeFile(int index) {
    final id = state.files[index].uploadId;
    if (id != null) {
      unawaited(ref.read(submissionUploadsProvider)?.drop(id));
    }
    state = state.copyWith(
      files: [...state.files]..removeAt(index),
      fileError: () => null,
    );
  }

  /// Continue on the answer step: true when it moved on to the questions;
  /// otherwise the answer step shows what is missing.
  bool next() {
    if (!_answerStepReady()) return false;
    state = state.copyWith(step: SubmitStep.questions, back: false);
    _save(state.draft);
    return true;
  }

  void back() {
    switch (state.step) {
      case SubmitStep.questions when _form.hasDeliverables:
        state = state.copyWith(step: SubmitStep.review, back: true);
      case SubmitStep.questions:
        state = state.copyWith(step: SubmitStep.answer, back: true);
      case SubmitStep.review:
        state = state.copyWith(
          step: SubmitStep.deliverables,
          deliverableIndex: _form.deliverables.length - 1,
          back: true,
        );
      case SubmitStep.deliverables when state.deliverableIndex > 0:
        state = state.copyWith(
          deliverableIndex: state.deliverableIndex - 1,
          answerTries: 0,
          back: true,
        );
      default:
        return;
    }
  }

  bool _answerStepReady() {
    final draft = state.draft;
    if (titleReady(draft) && answerReady(draft)) return true;
    state = state.copyWith(answerTries: state.answerTries + 1);
    return false;
  }

  /// Submit is live once every question is answered and nothing is still
  /// uploading (#37).
  bool canSend(SubmitForm form) =>
      !state.sending &&
      !state.uploading &&
      firstUnanswered(form, state.draft) == null;

  void _goingUp(Set<AttachmentFile> files, double progress) {
    if (!ref.mounted) return;
    state = state.copyWith(
      files: [
        for (final a in state.files)
          files.contains(a.file)
              ? a.copyWith(
                  status: AttachmentStatus.uploading,
                  progress: progress,
                )
              : a,
      ],
    );
  }

  Future<void> retrySend() => send(_form);

  /// Drops the draft once its answer is sent.
  Future<void> discard() =>
      ref.read(draftsProvider.notifier).discard([briefId]);

  /// Sends once every required answer is in. Null when something is missing
  /// or a send is already on its way. A live send carries the files, so
  /// their rows show them going up with it. An answer that lands once its
  /// account is no longer signed in leaves the flow and the drafts be.
  Future<SubmitResult?> send(SubmitForm form) async {
    if (form.hasDeliverables) {
      if (!_form.deliverables.indexed.every(
        (entry) => deliverableAnswerReady(state.draft, entry.$1),
      )) {
        review();
        return null;
      }
    } else if (!form.hasQuestions && !_answerStepReady()) {
      return null;
    }
    if (!canSend(form)) return null;
    final scope = ref.read(accountScopeProvider);
    state = state.copyWith(sending: true, failed: false, refusedFile: false);
    final draft = state.draft;
    final ahead = ref.read(submissionUploadsProvider) != null;
    final files = [
      for (final a in state.files)
        if (a.status == AttachmentStatus.done) a.file,
    ];
    final uploadIds = ahead
        ? [
            for (final a in state.files)
              if (a.status == AttachmentStatus.done) ?a.uploadId,
          ]
        : null;
    final going = ahead ? <AttachmentFile>{} : files.toSet();
    final result = await ref
        .read(submitServiceProvider)
        .submit(
          SubmitRequest(
            briefId: briefId,
            title: form.hasDeliverables
                ? submissionTitle(
                    ref
                            .read(submitOpeningProvider(briefId))
                            .value
                            ?.brief
                            ?.title ??
                        'the brief',
                  )
                : draft.title.trim(),
            answer: form.hasDeliverables
                ? deliverableText(draft, form.deliverables)
                : draft.answer.trim(),
            answers: {
              if (form.hasDeliverables)
                for (final (index, _) in form.deliverables.indexed)
                  deliverableKey(index): [
                    deliverableAnswer(draft, index).trim(),
                  ],
              for (final q in form.questions)
                q.id: [
                  for (final a in draft.answers[q.id] ?? const <String>[])
                    a.trim(),
                ],
            },
            files: ahead ? const [] : files,
            uploadIds: uploadIds,
            onProgress: (progress) => _goingUp(going, progress),
          ),
        );
    if (!ref.mounted || !scope.open) return result;
    final receipt = result.receipt;
    if (result.queued) {
      state = SubmitFlow(
        draft: state.draft,
        step: SubmitStep.sent,
        files: state.files,
        queued: true,
      );
    } else if (result.failure == SubmitFailure.blocked &&
        result.block != SubmitBlock.alreadySubmitted) {
      state = SubmitFlow(
        draft: state.draft,
        step: state.step,
        files: state.files,
        blocked: result.block ?? SubmitBlock.closed,
      );
      // Refused for good: the brief reads again, so it stops offering Start.
      ref.invalidate(briefDetailProvider(briefId));
    } else if (result.failure == SubmitFailure.uploadsGone) {
      state = state.copyWith(sending: false, failed: true);
      for (final a in state.files) {
        if (a.status == AttachmentStatus.done) retry(a.file);
      }
    } else if (receipt == null) {
      final resolvable =
          result.failure == SubmitFailure.assessmentRequired ||
          result.failure == SubmitFailure.kycRequired ||
          result.failure == SubmitFailure.underAge ||
          result.failure == SubmitFailure.closing;
      state = state.copyWith(
        sending: false,
        failed: !resolvable,
        refusedFile: result.failure == SubmitFailure.fileType,
        files: [
          for (final a in state.files)
            a.status == AttachmentStatus.uploading && going.contains(a.file)
                ? a.copyWith(status: AttachmentStatus.done, progress: 1)
                : a,
        ],
      );
    } else {
      await discard();
      if (!ref.mounted) return result;
      state = SubmitFlow(
        draft: Draft(briefId: briefId, editedAt: _now()),
        step: SubmitStep.sent,
        receipt: receipt,
      );
    }
    return result;
  }
}

final submitFlowProvider = NotifierProvider.autoDispose
    .family<SubmitFlowNotifier, SubmitFlow, String>(SubmitFlowNotifier.new);

/// The brief, its form, or why it cannot take a response.
final submitOpeningProvider = FutureProvider.autoDispose
    .family<SubmitOpening, String>(
      retry: (_, _) => null,
      (ref, briefId) => ref.watch(submitServiceProvider).open(briefId),
    );

/// Sign out and account deletion clear the autosaves earlier builds kept
/// under the `submit.draft.` keys.
Future<void> forgetSubmitDrafts(SharedPreferences prefs) => Future.wait([
  for (final key in prefs.getKeys())
    if (key.startsWith('submit.draft.')) prefs.remove(key),
]);
