#!/usr/bin/env python3
"""Generate every .4DForm. Object-name prefixes drive theming in cs.Shell.applyTheme()."""
import json
from pathlib import Path

FORMS = Path(__file__).resolve().parents[1] / "Project/Sources/Forms"
CLICK = ["onClick"]

class Page(dict):
    def add(self, name, type_, x, y, w, h, **kw):
        if type_ == "input":
            kw.setdefault("multiline", "yes" if kw.get("wordwrap") == "normal" else "no")
        self[name] = dict(type=type_, left=x, top=y, width=w, height=h, **kw)
    def rect(self, name, x, y, w, h, **kw):
        kw.setdefault("borderRadius", 10)
        self.add(name, "rectangle", x, y, w, h, **kw)
    def text(self, name, x, y, w, h, text, size=13, bold=False, **kw):
        if bold: kw["fontWeight"] = "bold"
        self.add(name, "text", x, y, w, h, text=text, fontSize=size, **kw)
    def bound(self, name, x, y, w, h, expr, size=13, bold=False, **kw):
        """Read-only, borderless value bound to Form."""
        if bold: kw["fontWeight"] = "bold"
        self.add(name, "input", x, y, w, h, dataSource=expr, fontSize=size, enterable=False, focusable=False,
                 borderStyle="none", hideFocusRing=True, fill="transparent", scrollbarVertical="hidden", **kw)
    def field(self, name, x, y, w, h, expr, hint="text", **kw):
        kw.setdefault("events", ["onDataChange"])
        self.add(name, "input", x, y, w, h, dataSource=expr, dataSourceTypeHint=hint, **kw)
    def button(self, name, x, y, w, h, text, **kw):
        self.add(name, "button", x, y, w, h, text=text, events=CLICK, **kw)
    def drop(self, name, x, y, w, expr):
        self.add(name, "dropdown", x, y, w, 24, dataSource=expr, dataSourceTypeHint="object", events=["onClick", "onDataChange"])
    def pic(self, name, x, y, w, h, expr, events=()):
        self.add(name, "input", x, y, w, h, dataSource=expr, dataSourceTypeHint="picture", pictureFormat="truncatedTopLeft",
                 enterable=False, focusable=False, borderStyle="none", fill="transparent",
                 scrollbarVertical="hidden", scrollbarHorizontal="hidden", events=list(events))
    def list(self, name, x, y, w, h, source, current, cols):
        columns = []
        for i, (key, title, width) in enumerate(cols):
            side = "right" if key in NUMBERS else "left"
            columns.append(dict(name=f"{name}_c{i}", dataSource=f"This.{key}", width=width, minWidth=20, truncateMode="withEllipsis",
                                enterable=False, verticalAlign="middle", textAlign=side, horizontalPadding=5,
                                header=dict(name=f"{name}_h{i}", text=title, textAlign=side, horizontalPadding=5)))
        self.add(name, "listbox", x, y, w, h, listboxType="collection", dataSource=source, currentItemSource=current,
                 selectionMode="single", resizingMode="legacy", rowHeight="26px", scrollbarHorizontal="automatic",
                 borderStyle="none", showHeaders=True, verticalLineStroke="transparent",
                 events=["onSelectionChange", "onDoubleClick", "onClick"], columns=columns)

# List columns that hold figures are aligned right.
NUMBERS = set("""kWhText occupied available revenueText beforeText afterText changeText feeText netText amountText total amount
quantity sessions stations billedText meteredText lossText costText salesText marginText before after change rows sites near price""".split())

def save(name, pages, width, height, **extra):
    d = FORMS / name
    d.mkdir(parents=True, exist_ok=True)
    form = {"$4d": {"version": "1", "kind": "form"}, "width": width, "height": height, "windowTitle": "ChargePoint",
            "destination": "detailScreen", "windowSizingX": "fixed", "windowSizingY": "fixed",
            "rightMargin": 0, "bottomMargin": 0, "menuBar": "Menu Bar #1", "pages": [{"objects": p} for p in pages]}
    form.update(extra)
    (d / "form.4DForm").write_text(json.dumps(form, indent="\t", ensure_ascii=False) + "\n")
    if "method" in form:
        (d / "method.4dm").write_text("Form.onFormEvent(FORM Event)\n" if name in ("Shell", "Ask") else METHODS[name])

METHODS = {}


# ---------------------------------------------------------------- shell
W, H = 1360, 800
p0 = Page(); p = [Page() for _ in range(8)]
p0.rect("bg_page", 0, 0, W, H, borderRadius=0)
p0.rect("rail_bar", 0, 0, 84, H, borderRadius=0)
for i, (label, icon) in enumerate([("Network", "network"), ("Performance", "performance"), ("Tariffs", "tariffs"), ("Dispatch", "dispatch"), ("Billing", "billing"), ("Energy", "energy"), ("Search", "search"), ("Settings", "settings")], 1):
    y = 58 + (i - 1) * 74
    p0.rect(f"navon_{i}", 6, y, 72, 64, borderRadius=12)
    p0.button(f"nav_{i}", 6, y, 72, 64, label, style="custom", icon=f"/RESOURCES/images/nav/{icon}.svg", textPlacement="bottom", imageHugsTitle=True,
              stroke="#FFFFFF", fontSize=11, shortcutAccel=True, shortcutKey=str(i), focusable=False, tooltip=f"{label} (⌘{i})")
p0.bound("rx_logo", 6, 12, 72, 34, "Form.logo", 26, True, textAlign="center")
p0.bound("tx_title", 96, 10, 300, 32, "Form.title", 23, True)
p0.bound("mu_crumb", 396, 19, 440, 18, "Form.crumb", 12)
p0.field("in_global", 940, 16, 240, 22, "Form.globalText", placeholder="Search stations, sessions, invoices…")
p0.button("btn_global", 1186, 13, 70, 28, "Search")
p0.button("btn_tour", 1262, 13, 90, 28, "Guided tour")
p0.rect("card_strip", 84, 748, 1276, 52, borderRadius=0)
p0.bound("tx_strip", 96, 753, 860, 42, "Form.strip", 12, wordwrap="normal", multiline="yes")
p0.button("btn_tourback", 964, 760, 70, 28, "Back")
p0.button("btn_tourdo", 1040, 760, 130, 28, "Do it for me")
p0.button("btn_tournext", 1176, 760, 80, 28, "Next")
p0.button("btn_tourend", 1262, 760, 90, 28, "End tour")

# 1 Network ---------------------------------------------------------------
a = p[0]
a.pic("pic_map", 84, 52, 880, 696, "Form.net.map", CLICK)
for i, label in enumerate(["Connectors usable", "Charging now", "Net revenue, 7 days", "Open work orders"]):
    x, y = 100 + (i % 2) * 158, 66 + (i // 2) * 74
    a.rect(f"card_k{i+1}", x, y, 150, 66)
    a.text(f"mu_k{i+1}", x + 12, y + 8, 134, 16, label, 11)
    a.bound(f"tx_k{i+1}", x + 8, y + 26, 138, 32, f"Form.net.k{i+1}", 21, True)
a.rect("card_layer", 100, 214, 308, 106)
a.text("mu_layer", 112, 224, 60, 18, "Colour by", 12)
a.drop("dd_layer", 180, 221, 216, "Form.net.ddLayer")
a.add("cb_public", "checkbox", 112, 254, 180, 20, text="Other public chargers", dataSource="Form.net.showPublic", dataSourceTypeHint="boolean", events=CLICK)
a.add("cb_labels", "checkbox", 296, 254, 104, 20, text="Names", dataSource="Form.net.showLabels", dataSourceTypeHint="boolean", events=CLICK)
a.bound("mu_legend", 108, 278, 296, 36, "Form.net.legend", 11, wordwrap="normal", multiline="yes")
a.button("btn_zin", 916, 610, 40, 28, "+"); a.button("btn_zout", 916, 642, 40, 28, "−"); a.button("btn_zfit", 916, 674, 40, 28, "All")
a.rect("card_ins", 972, 60, 380, 446)
a.bound("tx_sname", 982, 68, 360, 24, "Form.net.name", 17, True)
a.bound("mu_ssub", 982, 92, 360, 32, "Form.net.sub", 11, wordwrap="normal", multiline="yes")
a.pic("pic_day", 984, 128, 356, 74, "Form.net.day")
a.list("lb_con", 980, 208, 364, 164, "Form.net.connectors", "Form.net.connector", [("code", "Socket", 68), ("plug", "Plug", 119), ("status", "Status", 68), ("since", "Since", 94)])
a.button("btn_start", 982, 380, 118, 28, "Start session…"); a.button("btn_stop", 1104, 380, 118, 28, "End session…"); a.button("btn_fault", 1226, 380, 118, 28, "Report fault…")
a.button("btn_off", 982, 412, 118, 28, "Take offline…"); a.button("btn_on", 1104, 412, 118, 28, "Return"); a.button("btn_toperf", 1226, 412, 118, 28, "Performance")
a.bound("ac_nmsg", 982, 446, 360, 52, "Form.net.message", 12, wordwrap="normal", multiline="yes")
a.rect("card_att", 972, 514, 380, 226)
a.text("tx_hatt", 984, 522, 360, 20, "Needs attention · double-click to act", 13, True)
a.list("lb_att", 980, 546, 364, 188, "Form.net.attention", "Form.net.attentionItem", [("kind", "Type", 56), ("text", "What", 292)])

# 2 Performance -----------------------------------------------------------
b = p[1]
b.drop("dd_period", 100, 62, 150, "Form.perf.ddPeriod"); b.drop("dd_metric", 258, 62, 170, "Form.perf.ddMetric")
b.button("btn_allst", 436, 60, 130, 28, "Whole network"); b.button("btn_perfprev", 574, 60, 80, 28, "Preview"); b.button("btn_perfpdf", 660, 60, 80, 28, "PDF…")
b.list("lb_rank", 100, 98, 640, 642, "Form.perf.rows", "Form.perf.row", [("name", "Station", 176), ("siteType", "Type", 84), ("sessions", "Sessions", 70), ("kWhText", "kWh", 62), ("occupied", "Occupied", 72), ("available", "Available", 74), ("revenueText", "Revenue", 78)])
b.rect("card_heat", 752, 60, 592, 316)
b.bound("tx_heat", 762, 68, 570, 20, "Form.perf.heatTitle", 13, True)
b.pic("pic_heat", 764, 94, 568, 272, "Form.perf.heat", CLICK)
b.rect("card_trend", 752, 386, 592, 354)
b.bound("tx_trend", 762, 394, 570, 20, "Form.perf.trendTitle", 13, True)
b.pic("pic_trend", 764, 420, 568, 270, "Form.perf.trend", CLICK)
b.bound("mu_perfsum", 760, 698, 576, 36, "Form.perf.summary", 12, wordwrap="normal", multiline="yes")

# 3 Tariffs ---------------------------------------------------------------
c = p[2]
c.list("lb_plans", 100, 60, 300, 136, "Form.tar.plans", "Form.tar.plan", [("name", "Tariff plan", 130), ("stations", "Stations", 62), ("price", "Now", 92)])
c.list("lb_versions", 100, 204, 300, 136, "Form.tar.versions", "Form.tar.version", [("version", "Version", 60), ("state", "State", 90), ("from", "Applies from", 134)])
c.button("btn_draft", 100, 348, 146, 28, "New draft version"); c.button("btn_publish", 254, 348, 146, 28, "Publish…")
c.button("btn_tarprev", 100, 380, 146, 28, "Preview sheet"); c.button("btn_tarpdf", 254, 380, 146, 28, "Tariff sheet PDF…")
c.rect("card_fees", 100, 418, 300, 150)
c.text("tx_hfees", 112, 426, 200, 18, "Fees of this version", 13, True)
for i, (label, expr) in enumerate([("Connection fee, £", "Form.tar.sessionFee"), ("Idle fee, £ a minute", "Form.tar.idleFee"), ("Free minutes after charging", "Form.tar.grace")]):
    c.text(f"mu_fee{i}", 112, 452 + i * 26, 180, 18, label, 12); c.field(f"in_fee{i}", 300, 452 + i * 26, 88, 20, expr, "number")
c.button("btn_setfees", 254, 532, 136, 28, "Save fees")
c.bound("ac_tmsg", 98, 578, 304, 160, "Form.tar.message", 12, wordwrap="normal", multiline="yes")
c.rect("card_clock", 412, 60, 450, 348)
c.bound("tx_hclock", 422, 68, 430, 20, "Form.tar.clockTitle", 13, True)
c.pic("pic_tariff", 424, 94, 426, 306, "Form.tar.clock")
c.list("lb_bands", 412, 416, 450, 282, "Form.tar.bands", "Form.tar.band", [("dayKind", "Days", 90), ("label", "Band", 130), ("hours", "Hours", 110), ("price", "Per kWh", 100)])
c.text("mu_b0", 414, 712, 40, 18, "From", 12); c.field("in_bfrom", 452, 711, 44, 20, "Form.tar.fromHour", "number")
c.text("mu_b1", 504, 712, 24, 18, "to", 12); c.field("in_bto", 524, 711, 44, 20, "Form.tar.toHour", "number")
c.text("mu_b2", 578, 712, 80, 18, "pence/kWh", 12); c.field("in_bprice", 652, 711, 60, 20, "Form.tar.pence", "number")
c.button("btn_setband", 722, 707, 140, 28, "Save band")
c.rect("card_sim", 874, 60, 470, 680)
c.text("tx_hsim", 886, 68, 440, 20, "What if? Replay recorded sessions at these prices", 13, True)
c.text("mu_s0", 886, 98, 60, 18, "Over the", 12); c.drop("dd_lookback", 944, 95, 130, "Form.tar.ddLookback")
c.text("mu_s1", 1086, 98, 60, 18, "Elasticity", 12); c.field("in_elastic", 1148, 97, 50, 20, "Form.tar.elasticity", "number", tooltip="0 = drivers do not react. −0.4 = a 10 % higher price loses about 4 % of the energy.")
c.button("btn_sim", 1216, 92, 116, 28, "Simulate")
c.list("lb_sim", 882, 130, 454, 170, "Form.tar.result", "Form.tar.resultItem", [("what", "", 148), ("before", "Recorded", 98), ("after", "Simulated", 98), ("change", "Change", 92)])
c.pic("pic_sim", 886, 308, 446, 180, "Form.tar.simPic")
c.text("tx_hcust", 886, 496, 440, 18, "Effect on customers, net of VAT", 13, True)
c.list("lb_simcust", 882, 518, 454, 180, "Form.tar.customers", "Form.tar.customer", [("name", "Customer", 170), ("beforeText", "Recorded", 88), ("afterText", "Simulated", 88), ("changeText", "Change", 90)])
c.bound("mu_simnote", 882, 702, 454, 34, "Form.tar.simNote", 11, wordwrap="normal", multiline="yes")

# 4 Dispatch --------------------------------------------------------------
d = p[3]
d.button("btn_dprev", 100, 60, 36, 28, "◀"); d.button("btn_dtoday", 140, 60, 66, 28, "Today"); d.button("btn_dnext", 210, 60, 36, 28, "▶")
d.bound("tx_day", 254, 64, 240, 22, "Form.dis.dayTitle", 15, True)
d.bound("mu_wx", 500, 66, 476, 18, "Form.dis.weather", 12, textAlign="right")
d.rect("card_board", 98, 94, 880, 380, borderRadius=6)
d.pic("pic_board", 100, 96, 876, 376, "Form.dis.board", CLICK)
d.rect("card_queue", 986, 60, 366, 414)
d.text("tx_hqueue", 998, 68, 340, 20, "Waiting for a visit", 13, True)
d.list("lb_queue", 994, 92, 350, 374, "Form.dis.queue", "Form.dis.queueItem", [("priority", "P", 22), ("station", "Station", 113), ("title", "Work", 100), ("due", "Due", 98)])
d.rect("card_order", 100, 482, 1252, 258)
d.bound("tx_order", 112, 490, 700, 24, "Form.dis.title", 16, True)
d.bound("tx_oinfo", 112, 518, 700, 84, "Form.dis.info", 12, wordwrap="normal", multiline="yes")
d.button("btn_best", 116, 610, 150, 28, "Find the best visit"); d.button("btn_arrive", 272, 610, 130, 28, "Record arrival"); d.button("btn_complete", 408, 610, 130, 28, "Complete…"); d.button("btn_wocancel", 544, 610, 100, 28, "Cancel…")
d.button("btn_woprev", 650, 610, 76, 28, "Preview"); d.button("btn_wopdf", 732, 610, 76, 28, "PDF…")
d.text("mu_m0", 116, 650, 90, 18, "Or by hand:", 12); d.drop("dd_tech", 216, 647, 190, "Form.dis.ddTech")
d.text("mu_m1", 416, 650, 18, 18, "at", 12); d.field("in_time", 438, 649, 60, 20, "Form.dis.time"); d.button("btn_plan", 510, 645, 160, 28, "Plan on this day")
d.bound("ac_dmsg", 112, 680, 700, 54, "Form.dis.message", 12, wordwrap="normal", multiline="yes")
d.text("tx_hhist", 832, 492, 300, 18, "Service record", 13, True)
d.list("lb_whist", 828, 514, 516, 218, "Form.dis.history", "Form.dis.historyItem", [("when", "When", 96), ("kind", "Event", 82), ("detail", "Detail", 240), ("actor", "By", 82)])

# 5 Billing ---------------------------------------------------------------
e = p[4]
e.rect("card_run", 100, 60, 440, 330)
e.text("tx_hrun", 112, 68, 120, 20, "Monthly billing", 13, True); e.drop("dd_month", 236, 66, 130, "Form.bil.ddMonth"); e.button("btn_run", 376, 63, 152, 28, "Issue invoices")
e.bound("mu_run", 108, 94, 424, 34, "Form.bil.summary", 12, wordwrap="normal", multiline="yes")
e.list("lb_preview", 108, 130, 424, 252, "Form.bil.preview", "Form.bil.previewItem", [("name", "Will be invoiced", 178), ("sessions", "Sessions", 72), ("feeText", "Contract", 74), ("netText", "Net", 84)])
e.rect("card_held", 552, 60, 792, 330)
e.bound("tx_hheld", 562, 68, 440, 20, "Form.bil.heldTitle", 13, True)
e.button("btn_release", 1010, 63, 140, 28, "Release…"); e.button("btn_releaseall", 1156, 63, 176, 28, "Release all like this…")
e.list("lb_held", 560, 98, 776, 284, "Form.bil.held", "Form.bil.heldItem", [("number", "Session", 76), ("customer", "Customer", 128), ("station", "Station", 164), ("when", "Started", 94), ("amountText", "Net", 60), ("why", "Why it is held", 234)])
e.drop("dd_inv", 100, 400, 160, "Form.bil.ddStatus"); e.bound("ac_bmsg", 268, 398, 440, 34, "Form.bil.message", 12, wordwrap="normal", multiline="yes")
e.list("lb_inv", 100, 434, 608, 306, "Form.bil.invoices", "Form.bil.invoiceItem", [("number", "Number", 118), ("customer", "Customer", 160), ("period", "Period", 70), ("total", "Total", 82), ("status", "Status", 70), ("due", "Due", 90)])
e.rect("card_inv", 720, 400, 624, 340)
e.bound("tx_inv", 730, 408, 600, 22, "Form.bil.title", 16, True)
e.bound("mu_inv", 730, 432, 600, 34, "Form.bil.meta", 12, wordwrap="normal", multiline="yes")
e.list("lb_lines", 728, 470, 608, 180, "Form.bil.lines", "Form.bil.line", [("label", "Charge", 270), ("quantity", "Quantity", 100), ("price", "Unit price", 100), ("amount", "Amount", 120)])
e.bound("tx_itotal", 730, 656, 600, 22, "Form.bil.total", 14, True, textAlign="right")
e.button("btn_invprev", 732, 700, 90, 28, "Preview"); e.button("btn_invpdf", 828, 700, 90, 28, "PDF…"); e.button("btn_pay", 1010, 700, 160, 28, "Record payment…"); e.button("btn_credit", 1176, 700, 156, 28, "Credit note…")

# 6 Energy ----------------------------------------------------------------
f = p[5]
f.rect("card_mk", 100, 60, 616, 214); f.pic("pic_market", 112, 70, 592, 194, "Form.ene.market")
f.rect("card_co", 728, 60, 616, 214); f.pic("pic_carbon", 740, 70, 592, 194, "Form.ene.carbon")
f.button("btn_feeds", 100, 282, 170, 28, "Refresh energy data"); f.bound("mu_advice", 278, 280, 1060, 34, "Form.ene.advice", 12, wordwrap="normal", multiline="yes")
f.drop("dd_emonth", 100, 322, 150, "Form.ene.ddMonth"); f.bound("tx_esum", 256, 324, 680, 20, "Form.ene.summary", 13, True)
f.button("btn_eprev", 1140, 319, 90, 28, "Preview"); f.button("btn_epdf", 1236, 319, 108, 28, "Report PDF…")
f.list("lb_rec", 100, 354, 1244, 340, "Form.ene.rows", "Form.ene.row", [("mark", "", 24), ("station", "Station", 200), ("supplier", "Supplier", 160), ("billedText", "Billed kWh", 100), ("meteredText", "Metered kWh", 104), ("lossText", "Over meters", 90), ("costText", "Energy cost", 110), ("salesText", "Sales, net", 110), ("marginText", "Margin", 110), ("status", "Status", 100), ("reference", "Reference", 110)])
f.button("btn_approve", 100, 704, 130, 28, "Approve"); f.button("btn_approvewhy", 236, 704, 170, 28, "Approve with reason…"); f.button("btn_dispute", 412, 704, 120, 28, "Dispute…")
f.bound("ac_emsg", 540, 700, 804, 38, "Form.ene.message", 12, wordwrap="normal", multiline="yes")

# 7 Search ----------------------------------------------------------------
g = p[6]
g.rect("card_filters", 100, 60, 1244, 118)
x = 112
for name, label, w, kind, expr in [("in_q", "Text", 220, "text", "Form.sea.q"), ("dd_kind", "In", 126, "drop", "Form.sea.ddKind"), ("dd_status", "Status", 120, "drop", "Form.sea.ddStatus"), ("dd_station", "Station", 190, "drop", "Form.sea.ddStation"), ("in_from", "From", 90, "date", "Form.sea.fromDate"), ("in_to", "To", 90, "date", "Form.sea.toDate"), ("in_min", "£ at least", 66, "number", "Form.sea.minAmount"), ("in_max", "£ at most", 66, "number", "Form.sea.maxAmount")]:
    g.text("mu_f" + name, x, 68, w, 16, label, 11)
    if kind == "drop": g.drop(name, x, 85, w, expr)
    elif kind == "date": g.field(name, x, 87, w, 20, expr, kind, dateFormat="systemShort blankIfNull")
    elif kind == "number": g.field(name, x, 87, w, 20, expr, kind, numberFormat="###,##0.##;;")
    else: g.field(name, x, 87, w, 20, expr, kind)
    x += w + 12
g.button("btn_find", 1186, 82, 146, 28, "Search")
g.text("mu_saved", 112, 122, 120, 16, "Saved searches", 11); g.drop("dd_saved", 112, 140, 220, "Form.sea.ddSaved")
g.text("mu_hist", 344, 122, 120, 16, "Recent", 11); g.drop("dd_hist", 344, 140, 220, "Form.sea.ddHistory")
g.button("btn_save", 580, 137, 140, 28, "Save search…"); g.button("btn_unsave", 726, 137, 140, 28, "Delete saved"); g.button("btn_clear", 872, 137, 100, 28, "Clear"); g.button("btn_csv", 1186, 137, 146, 28, "Export CSV…")
g.bound("mu_count", 98, 186, 1200, 18, "Form.sea.count", 12)
g.list("lb_found", 100, 208, 1244, 532, "Form.sea.rows", "Form.sea.row", [("kind", "Kind", 92), ("title", "Record", 340), ("detail", "Context", 430), ("status", "Status", 100), ("when", "When", 130), ("amount", "Amount", 110)])

# 8 Settings --------------------------------------------------------------
h_ = p[7]
h_.rect("card_pref", 100, 60, 440, 400)
h_.text("tx_hpref", 116, 72, 300, 20, "Appearance and start", 14, True)
for i, (label, expr) in enumerate([("Appearance", "Form.set.ddAppearance"), ("Theme", "Form.set.ddTheme"), ("Accent", "Form.set.ddAccent"), ("List density", "Form.set.ddDensity"), ("Start on", "Form.set.ddLanding"), ("Map colours", "Form.set.ddLayer"), ("Usual period", "Form.set.ddPeriod")]):
    h_.text(f"mu_p{i}", 116, 108 + i * 36, 130, 18, label, 12); h_.drop(f"dd_pref{i}", 260, 105 + i * 36, 260, expr)
h_.text("mu_pop", 116, 364, 140, 18, "Operator name", 12); h_.field("in_operator", 260, 363, 256, 20, "Form.set.operator")
h_.bound("mu_popn", 112, 392, 416, 50, "Form.set.note", 11, wordwrap="normal", multiline="yes")
h_.rect("card_demo", 100, 472, 440, 268)
h_.text("tx_hdemo", 116, 484, 390, 20, "Demonstration data", 14, True)
h_.bound("mu_demo", 112, 510, 416, 130, "Form.set.demo", 12, wordwrap="normal", multiline="yes")
h_.button("btn_reset", 116, 696, 240, 28, "Reset demonstration data…")
h_.rect("card_feeds", 552, 60, 792, 680)
h_.text("tx_hfeed", 568, 72, 500, 20, "External information", 14, True)
h_.bound("mu_feednote", 564, 96, 768, 36, "Form.set.feedNote", 12, wordwrap="normal", multiline="yes")
for i, label in enumerate(["Wholesale price", "Carbon intensity", "Weather", "Public chargers"], 1):
    h_.button(f"btn_feed{i}", 568 + (i - 1) * 190, 140, 180, 28, label)
h_.bound("ac_feed", 564, 178, 768, 36, "Form.set.feedMessage", 12, wordwrap="normal", multiline="yes")
h_.list("lb_feeds", 560, 222, 776, 160, "Form.set.feeds", "Form.set.feed", [("name", "Source", 200), ("rows", "Rows", 60), ("at", "Retrieved (UTC)", 160), ("use", "Used for", 340)])
h_.text("tx_hpub", 568, 396, 500, 20, "Other operators mapped nearby", 14, True)
h_.list("lb_ops", 560, 420, 776, 312, "Form.set.operators", "Form.set.operatorItem", [("operator", "Operator", 420), ("sites", "Mapped sites", 120), ("near", "Within 5 km of our stations", 220)])

save("Shell", [p0] + p, W, H, method="method.4dm",
     events=["onLoad", "onUnload", "onClick", "onDoubleClick", "onSelectionChange", "onDataChange", "onCloseBox", "onTimer"])

# ---------------------------------------------------------------- one small dialog, configured by cs.Ask
n = Page()
n.bound("tx_h", 16, 14, 408, 24, "Form.title", 16, True)
n.bound("mu_h", 16, 42, 408, 36, "Form.hint", 12, wordwrap="normal", multiline="yes")
for i in range(3):
    y = 88 + i * 36
    n.bound(f"tx_l{i}", 16, y + 2, 120, 18, f"Form.label{i}", 13)
    n.drop(f"dd_{i}", 140, y - 1, 280, f"Form.drop{i}")
    n.field(f"in_{i}", 142, y + 1, 276, 20, f"Form.text{i}")
n.button("btn_ok", 322, 204, 102, 28, "OK", action="accept", defaultButton=True)
n.button("btn_no", 214, 204, 102, 28, "Cancel", action="cancel")
save("Ask", [Page(), n], 440, 248, method="method.4dm", events=["onLoad"])

# ---------------------------------------------------------------- printed documents (fixed ink on white)
def printer(name, height, page, events=None):
    METHODS[name] = "If (FORM Event.code=On Printing Detail)\n\tDOC_Style(\"%s\")\nEnd if\n" % name
    extra = dict(markerHeader=0, markerBody=height, markerBreak=height, markerFooter=height, events=["onPrintingDetail"])
    if events: extra["method"] = "method.4dm"
    save(name, [Page(), page], 555, height, **extra)

def label(pg, name, x, y, w, h, expr, size=9, bold=False, align=None, color="#211E33", **kw):
    if bold: kw["fontWeight"] = "bold"
    if align: kw["textAlign"] = align
    kw.setdefault("multiline", "yes" if kw.get("wordwrap") == "normal" else "no")
    pg.add(name, "input", x, y, w, h, dataSource=expr, fontSize=size, enterable=False, borderStyle="none",
           fill="transparent", stroke=color, scrollbarVertical="hidden", scrollbarHorizontal="hidden", **kw)

h = Page()
h.rect("band", 0, 0, 555, 44, borderRadius=6, fill="#231B45", stroke="#231B45")
label(h, "title", 12, 10, 330, 26, "Form.title", 19, True, color="#FFFFFF")
label(h, "number", 343, 13, 200, 22, "Form.number", 14, True, "right", color="#FFFFFF")
label(h, "sub", 0, 51, 400, 14, "Form.subtitle", 10, True, color="#5A46C8")
label(h, "pageno", 425, 51, 130, 14, "Form.pageLabel", 8, align="right", color="#625E78")
label(h, "left", 0, 70, 290, 70, "Form.left", 9, wordwrap="normal")
label(h, "right", 315, 70, 240, 70, "Form.right", 9, align="right", wordwrap="normal")
printer("DocHead", 142, h)
s = Page()
label(s, "c1", 0, 9, 555, 16, "Form.c1", 11, True, color="#5A46C8")
printer("DocSection", 28, s)
r = Page()
r.rect("shade", 0, 0, 555, 16, borderRadius=0, fill="#E9E6F4", stroke="#E9E6F4")
r.rect("flag", 0, 0, 555, 16, borderRadius=0, fill="#FBEBD0", stroke="#FBEBD0")
r.add("rule", "line", 0, 0, 555, 0, stroke="#211E33", strokeWidth=1)
for i in range(5):
    label(r, f"c{i+1}", 4 + i * 111, 2, 107, 13, f"Form.c{i+1}")
printer("DocRow", 17, r, True)
k = Page()
for i in range(4):
    label(k, f"c{i+1}", [4, 334, 409, 484][i], 4, [322, 70, 70, 70][i], 14, f"Form.c{i+1}")
k.add("rule", "line", 0, 19, 555, 0, stroke="#D9D6E4", strokeWidth=1)
printer("DocCheck", 20, k)
g = Page()
g.pic("figure", 0, 4, 555, 132, "Form.figure")
printer("DocFig", 140, g)
t = Page()
t.add("rule", "line", 0, 4, 555, 0, stroke="#B9B4D0", strokeWidth=1)
label(t, "footer", 0, 8, 420, 24, "Form.footer", 8, wordwrap="normal", color="#625E78")
label(t, "operator", 425, 8, 130, 12, "Form.operator", 8, True, "right")
printer("DocFoot", 34, t)
print("forms written")
