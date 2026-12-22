# Changelog

All notable changes to regexp are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project aims to adhere
to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- **Line-break modes, record independence and bounded starts for ripgrep.** `With_Line_Break_Mode` makes multiline
  anchors treat any line break, LF only, or CRLF as one boundary (`Line_Break_Mode_Type`). `Records_Are_Independent`
  proves that matching LF- or NUL-terminated records one by one keeps the expression's scope, so a caller can search
  record by record, and `May_Consume_Byte` conservatively tells whether a consuming state can match a byte.
  `Find_From_With_Captures` and `Next_With_Captures` take a `Last_Start` that bounds where the next match may start
  without shortening the subject, so matches, captures, anchors and lookaround keep the whole text. The matching
  entry points carry `Always_Terminates`.

### Changed

- **Hot matching workspaces scale with the compiled expression.** Epsilon-closure expansion now uses the actual state
  count instead of initializing the 2,048-state ceiling for every input unit, active-state lists skip inactive NFA
  slots, and each UTF-8 input position is decoded once. Simple range-union classes bypass the postfix evaluator, whose
  stack slots are overwritten without a redundant clear. Callers can combine `Required_Prefix` with `Find_From` to
  position bounded matching at a prefiltered candidate without changing byte-offset semantics. Deterministic
  consuming chains ending in a greedy one-or-more node use a direct bounded executor and expose their classification
  to streaming prefilters. Cancellation callbacks are polled immediately and then every 64 state transitions,
  retaining bounded cancellation latency without an indirect call on every transition. Absolute and non-multiline
  line anchors stop the search after their sole valid start position. Deterministic identical terminal bounded
  repeats use a single-pass run scanner instead of restarting their NFA at every byte, with a direct ASCII-range path
  and an x86-64 SSE2 range scanner (plus a portable scalar body) that preserve UTF-8 byte offsets, greedy/lazy
  selection, execution limits, and cancellation. The immutable shape API exposes exact case-sensitive ASCII terminal
  ranges so streaming adapters can share this proof without parsing patterns. Anchored expressions comprising a
  deterministic zero-or-more atom followed by a consuming chain use
  a direct executor with equivalent greedy, lazy, multiline, whole-word, and bounded-execution behavior. Structural
  queries expose terminal-run overlap, record-terminator exclusion, and anchored-star classification to bounded raw
  stream adapters. Mandatory-literal extraction follows the proven anchored-star suffix instead of stopping at its
  control split. Deterministic graph classifications are computed once during compilation and stored in the immutable
  expression instead of being rediscovered for every candidate start and raw input chunk.
  Specialized deterministic-run searches now return before constructing the general NFA workspaces, avoiding two
  2,048-state initializations and anchor inspection on every record handled by the direct executor.
  On x86-64, decimal terminal runs with minimum lengths one through three use an AVX2 executor compiled in an
  isolated unit. AVX2 availability is detected once when an immutable expression is compiled, then reused safely by
  concurrent matchers. Unaligned vector loads avoid scalar alignment prefixes on resumed searches, candidate and run
  lengths are derived directly from one unsigned vector range mask instead of rescanning bytes, and separately
  instantiated minimum-one, minimum-two, and minimum-three loops remove per-block mode branches. The minimum-three
  path rejects 64-byte blocks with one combined mask before entering exact run accounting, reducing work on sparse
  digit input without changing bounded-step results. Processors or
  operating systems without AVX2 state support retain the existing SSE2 path, and other targets retain the portable
  scalar body.

- **Unicode and byte character modes can now be scoped and nested.** `(?u:...)`
  selects UTF-8 code-point matching and `(?-u:...)` selects byte matching for
  that group. Mixed-mode expressions use the bounded per-path executor so each
  consuming state advances by its own unit while all public spans remain byte
  offsets.

- **The normal bounded search envelope is substantially larger.** Compiled
  sources now accept 1024 bytes and 2048 NFA states, the default execution
  budget is one million steps, and streaming cursors retain 16 KiB. All four
  ceilings remain explicit constants and over-limit outcomes remain errors.
- **Compiled expressions now have an explicit task-sharing contract.** A
  compiled `Regexp` is immutable and may be read concurrently; mutable match,
  stream, and token cursors remain local to one task at a time. This documents
  the existing pointer-free, package-state-free implementation and does not
  change matching behavior.
- **Literal, word, anchored, line, and literal-set compilers now accept a
  `Character_Mode`.** Their generated expressions can use the same UTF-8
  code-point semantics as `Compile`; the default remains byte-identical
  `ASCII_Mode`.

- **Matching with captures is around eight times faster.** Three working stores were
  sized by `Default_Max_States` and rebuilt at every starting position a search tried,
  so the cost of a search was set by the ceiling on states rather than by the expression
  in hand. `Add_Capture_State` kept a queue of capture sets beside its queue of states,
  and `Text_Range` carries default component values, so sixty-four kilobytes were
  initialised on entry however the array was declared — ninety-three per cent of the
  time spent matching, by profile. That queue is gone: `Enqueue` has already stored the
  captures in the thread set and a state is enqueued at most once, so they are read back
  from there. `Run_From_With_Captures` and `Run_From` now take their thread and state
  sets from the caller, which initialises them once per search instead of once per
  starting position, and both touch only `State_Count` entries. Clearing a thread writes
  its flag rather than its whole capture set.

  `Run_From` became a procedure with an `out` result, because SPARK does not allow a
  function to take `in out` parameters. Flow analysis reports fewer findings than before
  the change (32, from 36); no behaviour changed, and the suite is unaffected.

- **Search cursors now apply conservative literal planning.** Case-sensitive UTF-8
  cursors use deterministic prefixes, singleton ASCII classes contribute safe prefix
  bytes, and the new `Required_Literal` query exposes the longest mandatory literal run
  on a non-branching path. Scoped option and mixed character-mode expressions retain
  their original matching path, and public step-limit accounting is unchanged.

### Fixed

- **Zero-length all-match operations now advance by one UTF-8 code point.**
  Match cursors, summaries, capture iterators, overlapping searches, and
  replacement helpers no longer restart inside a multibyte character while
  preserving byte offsets in `UTF_8_Mode`.

- **A literal `p` or `P` in a character class no longer fails to compile.** Inside a
  class the parser tested the *unescaped* character for `p`/`P` and read it as the start
  of a Unicode property, so ordinary sets like `[dp]`, `[pq]` and `[^p]` were rejected as
  malformed properties. The property form is recognised on the escaped character now,
  which is where it was always written. **This changes the class dialect**: a property
  inside a class is `[\p{digit}]`, not `[\\p{digit}]` as before, and a bare `p` in a
  class is the letter. Properties outside a class (`\p{digit}`) are unaffected.

### Added

- **Complete Unicode 16.0 property classes and word boundaries.** UTF-8 mode
  now resolves the binary, general-category, script, script-extension, age,
  grapheme-break, word-break, and sentence-break properties and loose aliases
  pinned by `regex-syntax` 0.8.11. Class union, intersection, subtraction, and
  negation evaluate full code-point ranges. `\w`, `\W`, boundaries, and
  whole-word matching use the Unicode `Perl_Word` property.
- **Malformed UTF-8 search resumption.** Unicode atoms no longer consume invalid
  bytes, matching resumes at the following byte, and an invalid adjacent byte
  cannot manufacture a word boundary.
- **UTF-8 code-point matching.** Compiling a pattern with `Character_Mode => UTF_8_Mode`
  makes the matcher advance and match by code point rather than byte: `.` and
  quantifiers span whole code points, and character classes carry code points — positive
  ranges like `[α-ω]`, negated classes like `[^,]`, and multibyte literals all work.
  Class members above U+00FF are held in a per-`Regexp` interval pool, so the compiled
  state array is unchanged in size. `ASCII_Mode` (the default) is byte-identical, and
  match offsets remain byte offsets in both modes. The engine stays fully proven at
  `gnatprove --level=4`.
- Tri-platform CI: the suite and examples now build and run on Linux, macOS, and Windows
  (previously Linux only).

### Notes

- GNATprove is deliberately not run in CI (regexp's `--level=4` proof exceeds GitHub's
  job limits); it remains the local release gate via `tools/check_all`.
