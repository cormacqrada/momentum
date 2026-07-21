# Momentum PRD

Momentum is a mobile habit tracker focused on streak-based motivation and daily clarity.

## Core Habit Features

### Habit Card Components
Each habit card consists of:
* **Identity**: Emoji and Name.
* **Streak Metadata**: Current streak count with cadence information.
* **Interaction**: Checkbutton for daily completion.

### Streak Visualization: Contribution Graph
The card expands to show a contribution graph (inspired by HabitKit) spanning the last 3–4 months.
* **Layout**: 13 columns (weeks) by 7 rows (days), oriented left-to-right.
* **Dot States**:
    * **Completed**: Full color/saturation.
    
    * **Missed**: Dim/muted/low opacity.
    
    * **Not Yet Applicable**: Empty (for future dates or before habit inception).
* **Visual Principle**: Use color density over time to communicate consistency instead of relying solely on numbers.

## Habit Management

### Adding a Habit
Users tap an "Add" button to open a bottom sheet modal with the following inputs:

* **Name**: Free text field.
* **Emoji (Optional)**: For personalization.
* **Cadence**: The primary decision point.

### Supported Cadences
| Type | Description | Behavior |
| :--- | :--- | :--- |
| **Daily** | The strictest level. | Appears in "Due Today" every day. |
| **X times this day** | Multiple completions per day. | User specifies frequency. |
| **Specific Days** | Weekly schedule. | User selects days (e.g., Mon, Wed, Fri). |
| **X times this week** | Flexible weekly frequency. | Appears in "Available" section. |
| **X times this month** | Flexible monthly frequency. | Appears in "Available" section. |
| **Specific Date** | Monthly calendar anchor. | Appears on a set date (e.g., the 1st). |
| **Every N days** | Rolling interval. | Calculates next occurrence based on last completion. |

### Skipping, Pausing, Editing Habit 
Users can protect a streak during periods of planned or unplanned disruption — travel, illness, or any break — without resetting their progress.
Streak protection is accessed via long press on a habit card on the Habits tab. This opens a context sheet with three options alongside Edit and Archive: Skip Today (one-time, no streak impact, habit resets tomorrow), Pause (multi-day, user sets a return date, streak is frozen until that date), and Cancel to dismiss.
While a habit is paused its card on the Habits tab shows a small shield or pause glyph next to the streak counter — enough to communicate the state without adding a new element to the unpaused card design. The habit does not appear in Due Today during the pause window. On the Reflect tab, paused habits show their contribution graph in a greyed state, a pause badge instead of a streak count, and the return date in the insight chips.
Streak protection is an intentionally deliberate interaction — the long press friction is by design. It should not be something a user does reflexively.

## Programs

A Program is a structured learning path featuring a goal, milestones, and linked habits.

### Program Structure
* **Goal**: The top-level outcome (e.g., "Learn to Sew").
* **Milestones**: Discrete checkpoints triggered by:
    * **Thresholds**: Reaching a completion count.
    * **Manual Entry**: User-verified real-world achievements.
* **Linked Habits**: Existing habits that drive progress toward the program.

### Implementation & UI
* **Authoring**: Programs are written in **Markdown** for portability and ease of editing.
* **Program Tab UI**:
    * **Progress Path**: A sequence of milestones (Completed, Current, Upcoming).
    * **Counters**: Real-time updates of habit completions.
    * **Navigation**: Tappable linked habits that jump to the main view.

## Reflect
Reflect Tab (renamed from History)
The Reflect tab is a pattern recognition surface, not a stats dump. Its job is to help users understand what their consistency data actually means — surfacing insight, narrative, and trend rather than raw numbers.
The tab has three sections stacked vertically.
Monthly Recap sits at the top and leads with a one or two sentence narrative generated from the user's actual data — completion rate, streaks held through disruptions, habits that dropped and recovered. Below the prose, three summary stats: overall completion rate, longest active streak, and net habit improvement count for the month. The card is visually distinct from the rest of the tab — darker, more editorial — to signal that this is a reflection moment, not a data row.
This Week shows the current week as a day-column grid with per-habit dots stacked in each day, and a single weekly completion percentage. This is the same weekly view from the old History tab but reframed — the score is the primary element, the dot grid is the supporting detail.
By Habit shows one card per habit, each with a full contribution graph, three pattern insight chips derived from the user's data (strongest day of week, longest gap, trajectory), and a four-stat strip: current streak, best streak, 30-day completion rate, and all-time completions. The contribution graph here is larger and more analytical than the one on the Habits tab — this is the place to actually read your history.