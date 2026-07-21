
The Data Model Problem
The tension is that habits are time-based events (I read today) but milestones are completion-based achievements (I finished a book) — and those two things don't map cleanly to each other. Pages per day doesn't convert directly to "finished Chapter 3" because chapters have variable length and you might not know the page count.
The solution is a two-track progress model:
Automatic progress — habit completions increment a counter that feeds the program. Every "Read 20 pages" completion adds 20 to a running page total. This drives percentage bars and unlocks threshold-based milestones like "Read 500 pages total."
Manual checkpoints — milestones that represent real-world achievements the app can't measure (finished a chapter, finished a book) are user-confirmed. The app surfaces a prompt — "Ready to mark Book 1 complete?" — when the automatic counter suggests you're probably there, but the user makes the call. This is the trust-the-user principle from the PRD applied specifically to unmeasurable milestones.
So the event model looks like: every habit completion fires an event with a payload — {habit_id, date, quantity}. Programs subscribe to habit events and accumulate quantity toward both automatic thresholds and as a signal for when to surface manual checkpoint prompts. Milestones are either type A (auto-unlock at quantity threshold) or type B (user-confirmed, prompted by quantity signal).
For the reading program specifically: pages/day accumulate automatically, book completions are manual checkpoints, and the program path shows both types as distinct node styles.
The path alternates left/right like Duolingo — it creates the feeling of traversing terrain rather than scanning a list. A few things baked into the design worth calling out:
The two node types are visually distinct at a glance. Purple nodes are automatic — the app fired them when a page threshold was crossed, no user action needed. Green nodes are checkpoints — real-world moments (finishing a book) that only you can confirm. The capstone is pink and alone at the bottom, set apart as the finish line.
The checkpoint prompt at the top is the key interaction. When your accumulated page count signals you've probably finished a book, the app surfaces a nudge — not a pop-up interrupt, just a banner that lives above the path. You tap "Mark done" and the node fills in and the path animates forward. This is the bridge between the automatic data model (pages logged) and the unmeasurable milestone (book finished).
The header banner gives you the two numbers that matter most in parallel: books completed (the milestone count) and pages logged (the habit accumulation). Both are true simultaneously — you can see how your daily habit feeds the larger counter.
The locked nodes fade out but stay visible, which is the Duolingo insight — seeing the path ahead creates pull. You know exactly what's coming.
the markdown schema, then an AI-powered program generator.On the markdown schema: it needs to encode both node types (auto vs checkpoint), the quantity signal that triggers checkpoint prompts, the linked habit and what unit it tracks, and the capstone. Everything else the app infers.

# Read 10 Books

> A program to build a deep reading habit and complete 10 books across any genre.

## Config

habit: Read 20 pages
unit: pages
cadence: daily
color: #818cf8

## Milestones

- [auto] First 100 pages | threshold: 100
- [checkpoint] Book 1 complete | prompt: "You've logged ~100 pages. Ready to mark Book 1 done?" | signal: 100
- [auto] 500 pages total | threshold: 500
- [checkpoint] Book 2 complete | prompt: "Looks like you've finished another book. Mark it complete?" | signal: 250
- [auto] 1,000 pages total | threshold: 1000
- [checkpoint] Book 3 complete | prompt: "~280 pages logged this session. Book 3 done?" | signal: 300
- [auto] 1,500 pages total | threshold: 1500
- [checkpoint] Books 4–7 | prompt: "Keep marking books as you finish them." | signal: 250
- [auto] 3,000 pages total | threshold: 3000
- [capstone] Book 10 complete | prompt: "You've read 10 books. Mark the finish line." | signal: 250

## Notes

Chapters vary in length so book completions are always user-confirmed.
Page counts are estimates — trust yourself on when a book is done.

The schema is intentionally readable as plain text. The parser looks for four things: the ## Config block for habit binding, milestone type in brackets ([auto], [checkpoint], [capstone]), the threshold for auto-unlock, and the signal for when to surface the checkpoint prompt. Everything else is display copy.

Duolingo's path works because it makes abstract progress feel spatial — you can see where you are, what's ahead, and the locked future creates anticipation rather than overwhelm. That's exactly the right energy for a reading program.
The data model question is the interesting one to solve first though.


Now the generator — an AI-powered artifact that takes basic input and produces a ready-to-use markdown doc:
The generator on another site takes four meaningful inputs — goal, habit, unit, cadence — plus optional context and an accent color, then calls Claude to produce a structured milestone plan. It renders in two views: a path preview showing the milestone sequence with type badges, and the raw markdown you'd import into Momentum.
A few design decisions worth noting:
The AI handles the hard part — figuring out what the natural checkpoints are for a given goal, what thresholds make sense for auto milestones, and how to space them so the path feels rewarding rather than front-loaded. For "Read 10 Books" it knows to use page thresholds for autos and book completions for checkpoints. For "Run a half marathon" it would use km thresholds and race-distance checkpoints. The context field is where you'd tell it things the unit count can't express — "chapters vary in length," "I'm a beginner," "targeting 6 months."
The markdown output is immediately importable — paste it into a file, drop it into Momentum, done. The copy button gets it to your clipboard in one tap.