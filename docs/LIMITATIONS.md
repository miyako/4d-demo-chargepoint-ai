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
- Tested on macOS with 4D 21.3 LTS. Windows, client/server and a built (compiled, merged) application were not tested.
- GUI checks used posted mouse clicks and keystrokes on a few controls. Dialogs, file pickers, print preview and double-clicks were not exercised. Posted input to the map and keyboard only arrives while 4D is the active application, so `Scripts/capture.sh` brings it to the front.
- tool4d cannot render SVG, so headless tests check the SVG source; rendering was checked in the full application.
- Speed was only checked with the sample data (about 17,000 sessions).

**Name.** The project name comes from the assignment brief. This demonstration is not affiliated with, or endorsed by, ChargePoint, Inc. *Peninsula Charging*, its sites, people and customers are invented; the towns are real.
