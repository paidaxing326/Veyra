# Veyra design brief — M1.2

## Personality

Calm, focused, premium native Mac. Veyra should feel like a well-made Apple-design-award-adjacent utility, not a web wrapper. It is a tool you keep open all day: quiet surfaces, strong hierarchy, no visual noise.

## Visual direction

- **Accent**: indigo/violet `#5B5BD6` with a soft lavender tint for selected states.
- **Neutrals**: system window background, card background, subtle separators, warm gray secondary text.
- **Priority colors**: high = coral red, medium = amber, low = ocean blue, none = secondary gray.
- **Shape language**: 10–14 pt corner radius for controls, 16–20 pt for cards, 8 pt for pills.
- **Depth**: very soft shadows (`black.opacity(0.06)`, radius 10–16, y 4–8); use material for sidebar/toolbar, not heavy shadows.
- **Typography**: SF Pro. Large title 26–30 semibold; screen title 20 semibold; body 13–14; caption 11; section header 11 uppercase with 0.6 tracking.
- **Spacing**: 8 pt base grid; 12/16/20/24 for sections; 20–24 window padding.

## Layout

- Sidebar: 240–280 pt, translucent material, grouped smart lists, projects with color dots, tags with pills, counts on the right.
- Task list: flexible, generous row height (48–56), hover highlight, selected row accent tint, pin/priority/due metadata as compact chips.
- Detail pane: 360–420 pt, card-like grouped sections, large editable title, chips for tags, recurrence editor with weekday buttons.
- Calendar: 6-row month grid, weekend tint, today accent circle, task chips with project color.
- Quick Add: floating panel 480×420, large title field, chips for due/priority/project, `Enter` to add, `Esc` to cancel, `⌘Enter` to add.

## Components to build

- `VeyraTheme` — colors, spacing, radii, typography helpers.
- `CardBackground` — rounded card with subtle shadow.
- `SidebarRow` — icon, title, count, selection state.
- `TagPill` — compact rounded pill with optional remove.
- `PriorityIndicator` — colored dot/bar.
- `CheckboxButton` — animated circle/checkmark with spring.
- `EmptyStateView` — gradient orb, SF Symbol, title, subtitle, action.
- `SectionHeader` — uppercase small caption.
- `PillPicker` — segmented control for recurrence frequency.
- `WeekdayPicker` — 7 circular toggle buttons.
- `TaskRow` — hover/selection, metadata chips, pin indicator.

## Interaction

- Keyboard-first: `⌘N` new task, `⌘F` search, `⌘⇧C` calendar, `Space` toggle complete, `⌘⌫` delete, `⌘,` settings.
- Checkbox uses spring animation and haptic-like visual feedback (scale + color).
- List selection animates; detail pane crossfades.
- Empty states are intentional, not blank.
- Destructive actions require confirmation or undo.

## Accessibility

- VoiceOver labels for every control.
- Keyboard navigation for sidebar, list, detail.
- Minimum contrast 4.5:1 for text.
- Respect Reduce Motion and Reduce Transparency.
- Dynamic Type where practical.

## Non-negotiables

- Do not copy TickTick icons, colors, strings, or layout pixel-for-pixel.
- Use SF Symbols and original composition.
- Dark mode must look intentional, not inverted.
- No network, no telemetry, no account UI.
