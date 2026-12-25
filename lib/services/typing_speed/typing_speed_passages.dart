part of '../typing_speed_service.dart';

/// Built-in reference passages (multi-sentence so the sentence counters and
/// the wrong-sentence penalty have something to work with).
const List<TypingPassage> kTypingPassages = <TypingPassage>[
  TypingPassage(
    id: 'warmup',
    title: 'Warm-up Lap',
    text:
        'The quick brown fox jumps over the lazy dog. Pack my box with five dozen liquor jugs. '
        'A journey of a thousand miles begins with a single step. Keep your hands relaxed and let the rhythm build.',
  ),
  TypingPassage(
    id: 'focus',
    title: 'Deep Focus',
    text:
        'Speed is useless without accuracy. Every wrong word costs you momentum, and every wrong sentence drags the car back. '
        'Breathe, look ahead, and trust your fingers. The clock rewards patience as much as haste.',
  ),
  TypingPassage(
    id: 'code',
    title: 'Code & Keys',
    text:
        'A clean function does one thing well. Name variables for the reader, not the writer. '
        'Tests are the cheapest documentation you will ever write. Ship small, measure, then iterate.',
  ),
  TypingPassage(
    id: 'office',
    title: 'Office Notes',
    text:
        'Please review the attached report before Friday. The budget needs a second look, and the timeline moved by two days. '
        'Reply with your comments so we can close the open questions. Thank you for the quick turnaround.',
  ),
  TypingPassage(
    id: 'bangla',
    title: 'বাংলা অনুশীলন',
    text:
        'ধীরে শুরু করো কিন্তু থেমো না। প্রতিটি ভুল শব্দ তোমার গতি কমিয়ে দেয়। '
        'নিয়মিত অনুশীলনই দ্রুততার সবচেয়ে ভালো উপায়। মনোযোগ ধরে রাখো, তাহলেই জয় আসবে।',
  ),
];
