# Design rationale

## Two concepts

**A. Record console.** A tree of stations, chargers and connectors on the left, tabbed record forms in the middle, a log at the bottom. Quick to build and dense, but it hides the two questions a network controller asks first: *where* is the problem, and *who is close enough* to fix it. Money and energy would sit in distant tabs.

```
┌ Tree ───┬ Station │ Charger │ Tariff │ Invoice ┐
│ BOD     │ fields…                              │
│  BOD-1  │ fields…                              │
├─────────┴──────────────── event log ───────────┤
```

**B. Map-first control room (chosen).** The peninsula fills the first screen; the empty north-west sea holds the key figures. An inspector on the right keeps the station and the attention list in view. Other workspaces each have one dominant picture: heat map, price clock, day board, price and carbon curves.

```
┌rail┬ map with figures over the sea ┬ station  ┐
│    │                               ├──────────┤
│    │                               │ attention│
├────┴ tour and hints ───────────────┴──────────┤
```

B was chosen because location drives faults, visits and competition, and because a list of problems that opens the right workspace replaces menu hunting. The cost is a fixed 1360 × 800 window.

## Principles

- **Pictures are controls.** Click a station, an hour, a bar or a job to go to its records.
- **Every refusal gives its reason** in the workspace, not in a stack of dialogs. Destructive actions ask first.
- **Colour has one meaning.** Green, amber and red mean service state on the map and priority on the board. Status is always written as well.
- **Three themes** (Tideline, Moorland, Harbour night), each light and dark, with five accents and two list densities. ⌘1–⌘8 switch workspace.
- **Paper is separate.** Documents have their own header band, table style and page numbers.
