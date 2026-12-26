# Limitations

**Product**
- No live link to chargers (OCPP). Sessions and faults are entered in the control room or come from sample data.
- Drive times are estimates from straight-line distance, not routes.
- The simulator assumes one constant elasticity and no shift between hours. It is not a forecast.
- One currency (GBP), one VAT rate (20 %), no accounting export, no e-mail delivery.
- No user accounts or permissions; the audit records the system user name.
- Fixed 1360 × 800 window. English only. Pictures have no text alternative for screen readers; the lists beside them carry most of the same information.
- Contract credit limits are stored but not enforced.
- Technicians work the same shift every day; there is no holiday calendar.

**Testing**
- Tested on macOS with 4D 21.3 LTS. The compiled project file (`.4DZ`) passes the same tests. Windows, client/server and a standalone application were not tested; building one needs the 4D Volume Desktop of the same version.
- **Open problem:** double-clicking a supplier bill on the Energy page did not open its sessions in the posted-click test (2 of 2 attempts). The same action works when called directly, and double-clicks on three other lists work, so the cause is not known yet. Until then, search for the station's sessions in Search.
- GUI checks used posted clicks and keystrokes, not a person. File pickers were not exercised. Print preview was run for two of the five documents without errors, but its pages were not looked at. The last dialog check, rebuilding the data after typing RESET, ran while the screen was locked and needs repeating.
- Posted input to the map and keyboard only arrives while the screen is unlocked and 4D is the active application, so the scripts bring it to the front.
- tool4d cannot render SVG, so headless tests check the SVG source; rendering was checked in the full application.
- Speed was only checked with the sample data (about 17,000 sessions).

**Name.** The project name comes from the assignment brief. This demonstration is not affiliated with, or endorsed by, ChargePoint, Inc. *Peninsula Charging*, its sites, people and customers are invented; the towns are real.
