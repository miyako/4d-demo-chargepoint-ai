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
- Posted double-clicks sometimes reach 4D as two single clicks. An event trace showed this on three lists, so `Scripts/dialogs.sh` posts a missed one again, up to four times, and records the count. Every double-click that arrived opened the right record. A real mouse was not tested.
- GUI checks used posted clicks and keystrokes, not a person. The CSV save panel opens with the right name, but choosing a file in it could not be automated; the PDF save panels were not opened. The code that writes the files is tested separately for PDFs, and for the CSV text.
- Posted input to the map and keyboard only arrives while the screen is unlocked and 4D is the active application, so the scripts bring it to the front.
- tool4d cannot render SVG, so headless tests check the SVG source; rendering was checked in the full application.
- Speed was only checked with the sample data (about 17,000 sessions).

**Name.** The project name comes from the assignment brief. This demonstration is not affiliated with, or endorsed by, ChargePoint, Inc. *Peninsula Charging*, its sites, people and customers are invented; the towns are real.
