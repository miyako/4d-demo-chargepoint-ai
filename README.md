# ChargePoint

A native 4D desktop application for running a regional EV charging network: stations and connectors, versioned tariffs, faults and maintenance visits, contracts, sessions, invoices and energy purchases.

**Site:** https://miyako.github.io/4d-demo-chargepoint-ai/ · **Brochure:** [PDF](site/public/ChargePoint-brochure.pdf) · Built from [BRIEF.md](BRIEF.md) and [INSTRUCTIONS.md](INSTRUCTIONS.md)

> A demonstration, not affiliated with or endorsed by ChargePoint, Inc. The operator *Peninsula Charging*, its sites, people and customers are invented.

![Network workspace](docs/screenshots/network.png)

## Features
- **Network explorer:** a map of Cornwall and Devon with live connector states, revenue, occupancy or margin, and a list of what needs attention.
- **Station performance:** ranking, occupancy heat map and trend; click any mark to see its sessions.
- **Tariff simulator:** immutable published versions, drafts, and a replay of recorded sessions at new prices.
- **Maintenance dispatch:** a day board that checks skill, shift, clashes and driving time, and finds the earliest visit.
- **Billing:** monthly runs that never bill a session twice, held exceptions, part payments, credit notes.
- **Energy:** supplier bills against meters, with wholesale price and carbon forecast.
- **Search:** combined criteria, saved searches, recent terms, CSV export.
- **Documents:** [invoice](docs/samples/invoice.pdf), [energy report](docs/samples/energy-billing-report.pdf), [station performance](docs/samples/station-performance.pdf), [work order](docs/samples/work-order.pdf), [tariff sheet](docs/samples/tariff-sheet.pdf).
- **Personalisation:** three themes, light/dark/system, accents, density, start page.

| ![Dispatch](docs/screenshots/dispatch.png) | ![Tariffs](docs/screenshots/tariffs.png) |
|---|---|
| ![Billing](docs/screenshots/billing.png) | ![Performance](docs/screenshots/performance-harbour.png) |

## Install and launch
Requires **4D 21.3 LTS**. No plug-ins or components.

1. Clone this repository.
2. Open `Project/ChargePoint.4DProject` in 4D and choose **New data file**.
3. The sample network is built around the current time (a few seconds). Press **Guided tour**.

Existing data is never overwritten at startup. *Settings ▸ Reset demonstration data* deletes everything, after you type RESET.

## Walkthrough
The tour has nine steps on real records; **Do it for me** performs each one.

1. Bodmin Moor Hub shows amber: a rapid connector has failed.
2. Plan the priority 1 visit.
3. Record the repair; the connector is available again.
4. Raise the rapid peak price to 69p in a draft and simulate 30 days.
5. Open the busiest hour of the heat map.
6. Dispute the Launceston energy bill, 17 % above the meters.
7. Release the sessions Kestrel Couriers made after their contract lapsed.
8. Issue the month's invoices. Issue again: nothing is left to bill.
9. Finish, or reset and start over.

## Test
```sh
Scripts/test.sh
```
Compiles, runs the acceptance tests on a new data file, then reopens it. `Scripts/capture.sh` drives the full 4D application, and needs an unlocked screen (it brings 4D to the front for the input checks): live API calls, PDFs, screenshots, posted input, reset and tour. `Scripts/dialogs.sh` answers the dialogs and double-clicks the lists. `Scripts/build.sh` builds the compiled project file and tests it. `Scripts/launch.sh` starts it as a user would. Set `TOOL4D` or `FOURD_APP` if 4D is elsewhere.

| Check | Kind | Result | Evidence |
|---|---|---|---|
| Whole-project compile | compiler | no errors or warnings | [compile.json](Evidence/compile.json) |
| Acceptance tests, fresh data | automated, headless | 123/123 | [test-results.json](Evidence/test-results.json) |
| Reopen the same data | automated, headless | 4/4 | [reopen-results.json](Evidence/reopen-results.json) |
| Load every form | headless runtime | 8/8 | [forms.json](Evidence/forms.json) |
| Form schema, form audits, language server, catalog DTD | static | pass; one advisory on the dialog's default button | 4D skills tools |
| Live API calls | real runtime | 4/4 | [api-run.json](Evidence/api-run.json) |
| PDFs | real runtime | 5 documents | [pdf-run.json](Evidence/pdf-run.json) |
| Clicks, keyboard, reset and full tour | real window, posted by code | 9/9 at commit `2c7d492` | [gui-clicks.json](Evidence/gui-clicks.json) |
| Same, after the later fixes | real window | reset and tour 5/5; the 4 click and keyboard checks need a rerun (the screen was locked) | [gui-clicks-rerun.json](Evidence/gui-clicks-rerun.json) |
| Dialogs and double-clicks | real window, posted by code | 31/34; 2 failures are open, 1 needs a rerun (see [Limitations](docs/LIMITATIONS.md)) | [dialogs.json](Evidence/dialogs.json) |
| Compiled project file (`.4DZ`), same tests | automated, headless | 123/123 and 4/4 | [compiled-results.json](Evidence/compiled-results.json) |
| Print preview, invoice and work order | real runtime | opens in macOS Preview; pages not looked at | observed, not recorded |
| Normal launch, new and existing data | real runtime | window opens | observed, not recorded |
| File pickers | — | **not tested** | |
| Windows, client/server, standalone application | — | **not tested** | |

## Documentation
[Domain and schema](docs/DOMAIN.md) · [Architecture](docs/ARCHITECTURE.md) · [Design](docs/DESIGN.md) · [External data](docs/API.md) · [User guide](docs/USER_GUIDE.md) · [Limitations](docs/LIMITATIONS.md)

## Tokens and work time
<!-- metrics -->
Model: Claude Opus 5.6 in Claude Code, one session, no subagents. Measured from the session transcript at 2026-12-26 21:57 UTC with [Scripts/usage.py](Scripts/usage.py).

| Tokens | Whole session |
|---|---:|
| Input, uncached | 228 |
| Input, written to cache | 1,056,885 |
| Input, read from cache | 24,964,346 |
| Output | 287,709 |
| **Total** | **26,309,168** |

**Work time:** about 82 minutes, including tool runs and excluding waits for the next instruction. The session covers a short OpenRouter check and the whole assignment.

Not counted: requests after the measurement, and the automatic summary of the conversation if the transcript does not log it.
<!-- /metrics -->

## Artwork
Three illustrations for the site and brochure were generated with Gemini Nano Banana 3 (`google/gemini-nano-banana-3`) through OpenRouter for US$0.14. Screenshots and PDFs come from the running application.

## 4D skills used
From [miyako/skills](https://github.com/miyako/skills), `4d-skills` read as reference files: commit `e7cbe3f` during the build, then `e0f2ad7` for a review of the finished code. That review found two bugs, now fixed and tested: a data refresh ignored records locked by another session, and tariff fees were changed before they were checked.

| Skill | Used for |
|---|---|
| `AGENTS.md` | routing between skills |
| `4dform` | forms, list boxes, buttons, schema and audit scripts |
| `4dcatalog` | catalog XML, DTD and UUID checks |
| `4dlang` | language pitfalls |
| `4dorda` | queries, saving, locking, null safety |
| `4dlsp` | code diagnostics |

Structure and some helper code follow the earlier demonstration [PortFlow](https://github.com/miyako/4d-demo-portflow-ai).

## Data credits
Map and charger data © OpenStreetMap contributors, [ODbL 1.0](https://www.openstreetmap.org/copyright). Wholesale prices: Elexon. Carbon forecast: NESO Carbon Intensity API, CC BY 4.0. Weather: Open-Meteo, CC BY 4.0. Saved samples of these responses are in `Resources/fixtures`.
