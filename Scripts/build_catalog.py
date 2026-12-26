#!/usr/bin/env python3
"""Generate Project/Sources/catalog.4DCatalog from a compact schema description."""
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
# field spec: name:type  types: i=longint b=bool r=real d=date aN=alpha(N) t=text ; ">Table/rel/inverse" = foreign key
SCHEMA = """
TariffPlan code:a12 name:a60 description:a160
Station code:a12 name:a60 town:a40 lat:r lon:r siteType:a16 hostName:a60 gridKW:i openedMin:i planID>TariffPlan/plan/stations
Charger stationID>Station/station/chargers code:a16 maker:a40 maxKW:i serial:a24 installedMin:i warrantyUntilMin:i
Connector chargerID>Charger/charger/connectors code:a20 plug:a12 powerKW:i status:a12 statusSinceMin:i meterKWh:r revision:i
ConnectorEvent connectorID>Connector/connector/events atMin:i status:a12 reason:a160 actor:a40
TariffVersion planID>TariffPlan/plan/versions version:i status:a12 validFromMin:i publishedMin:i sessionFee:r idleFeePerMin:r idleGraceMin:i note:a160
TariffBand versionID>TariffVersion/tariffVersion/bands dayKind:a8 fromHour:i toHour:i label:a24 pricePerKWh:r
Customer code:a12 name:a80 kind:a16 email:a80 address:a160
Contract number:a20 customerID>Customer/customer/contracts startMin:i endMin:i discountPct:r monthlyFee:r creditLimit:r paymentDays:i status:a12
ChargingSession number:a20 connectorID>Connector/connector/sessions customerID>Customer/customer/sessions contractID>Contract/contract/sessions tariffVersionID>TariffVersion/tariffVersion/sessions startMin:i chargeEndMin:i endMin:i meterStart:r meterEnd:r energyKWh:r channel:a12 status:a12 energyAmount:r discountAmount:r idleAmount:r sessionFee:r netAmount:r reviewNote:a160
SessionBand sessionID>ChargingSession/session/bands label:a24 kWh:r price:r amount:r
Fault number:a20 connectorID>Connector/connector/faults code:a16 severity:a10 description:a160 source:a16 status:a12 reportedMin:i resolvedMin:i
Skill code:a12 name:a60
Technician code:a12 name:a60 homeTown:a40 lat:r lon:r shiftFromHour:i shiftToHour:i active:b revision:i
TechnicianSkill technicianID>Technician/technician/skills skillID>Skill/skill/technicians
WorkOrder number:a20 stationID>Station/station/workOrders faultID>Fault/fault/workOrders technicianID>Technician/technician/workOrders skillID>Skill/skill/workOrders kind:a12 title:a120 priority:i status:a12 raisedMin:i dueMin:i estimateMin:i plannedStartMin:i plannedEndMin:i startedMin:i completedMin:i resolution:a200
Supplier code:a12 name:a60
EnergyPurchase reference:a24 stationID>Station/station/purchases supplierID>Supplier/supplier/purchases periodFromMin:i periodToMin:i billedKWh:r unitRate:r standingCharge:r amount:r status:a12 remark:a160 decidedMin:i
BillingRun number:a20 periodFromMin:i periodToMin:i createdMin:i actor:a40
Invoice number:a20 runID>BillingRun/run/invoices customerID>Customer/customer/invoices contractID>Contract/contract/invoices kind:a8 status:a12 issuedMin:i dueMin:i billedTo:a200 periodFromMin:i periodToMin:i netAmount:r taxRate:r taxAmount:r totalAmount:r creditsNumber:a20 reason:a160
InvoiceLine invoiceID>Invoice/invoice/lines position:i label:a120 quantity:r unit:a12 unitPrice:r amount:r
InvoiceSession invoiceID>Invoice/invoice/sessions sessionID>ChargingSession/session/invoices amount:r
Payment invoiceID>Invoice/invoice/payments paidMin:i amount:r method:a20
AuditEvent subject:a20 subjectID:i atMin:i kind:a24 actor:a40 detail:t
Counter key:a32 value:i
MarketPrice slotMin:i price:r source:a200 retrievedAt:a32
CarbonSlot slotMin:i intensity:r level:a16 source:a200 retrievedAt:a32
WeatherHour hourMin:i tempC:r gustKmh:r rainPct:r source:a200 retrievedAt:a32
PublicCharger osmRef:a24 name:a80 operator:a80 lat:r lon:r source:a200 retrievedAt:a32
"""
UNIQUE = {("TariffPlan","code"),("Station","code"),("Charger","code"),("Connector","code"),("Customer","code"),("Contract","number"),("ChargingSession","number"),("Fault","number"),("Skill","code"),("Technician","code"),("WorkOrder","number"),("Supplier","code"),("EnergyPurchase","reference"),("BillingRun","number"),("Invoice","number"),("Counter","key")}
TYPES = {"i":4,"b":1,"r":6,"d":8,"t":14}
tables=[]
for tid,line in enumerate(SCHEMA.strip().splitlines(),1):
    name,*specs=line.split()
    fields=[("ID","i",None)]
    for s in specs:
        if ">" in s:
            f,target=s.split(">"); fields.append((f,"i",target.split("/")))
        else:
            f,t=s.split(":"); fields.append((f,t,None))
    tables.append((tid,name,fields))
tu=lambda t:f"A{t:03d}"+"0"*28
fu=lambda t,f:f"F{t:03d}{f:04d}"+"0"*24
x=['<?xml version="1.0" encoding="UTF-8"?>','<!DOCTYPE base SYSTEM "http://www.4d.com/dtd/2007/base.dtd" >',
   '<base name="ChargePoint" uuid="B'+"0"*31+'" collation_locale="en-gb">','  <schema name="DEFAULT_SCHEMA"/>']
for tid,name,fields in tables:
    x.append(f'  <table name="{name}" uuid="{tu(tid)}" id="{tid}">')
    for fid,(f,t,fk) in enumerate(fields,1):
        a=f'    <field name="{f}" uuid="{fu(tid,fid)}" type="{10 if t[0]=="a" else TYPES[t]}"'
        if t[0]=="a": a+=f' limiting_length="{t[1:]}"'
        if f=="ID": a+=' unique="true" autosequence="true" not_null="true"'
        else:
            if (name,f) in UNIQUE: a+=' unique="true"'
            a+=' never_null="true"'
        x.append(a+f' id="{fid}"/>')
    x.append(f'    <primary_key field_name="ID" field_uuid="{fu(tid,1)}"/>\n  </table>')
ids={n:t for t,n,_ in tables}
ref=lambda t,f,fn,tn:f'<field_ref uuid="{fu(t,f)}" name="{fn}"><table_ref uuid="{tu(t)}" name="{tn}"/></field_ref>'
rel=0
for tid,name,fields in tables:
    for fid,(f,t,fk) in enumerate(fields,1):
        if fk:
            rel+=1; target,n1,n2=fk
            x.append(f'  <relation name_Nto1="{n1}" name_1toN="{n2}" uuid="D{rel:03d}'+"0"*28+'" auto_load_Nto1="false" auto_load_1toN="false" integrity="reject" state="1">')
            x.append(f'    <related_field kind="source">{ref(tid,fid,f,name)}</related_field>')
            x.append(f'    <related_field kind="destination">{ref(ids[target],1,"ID",target)}</related_field>\n  </relation>')
for tid,name,fields in tables:
    for fid,(f,t,fk) in enumerate(fields,1):
        if f=="ID" or fk or (name,f) in UNIQUE or f in("status","startMin","atMin","hourMin","slotMin","plannedStartMin","subjectID","periodFromMin"):
            uq="true" if (f=="ID" or (name,f) in UNIQUE) else "false"
            x.append(f'  <index kind="regular" unique_keys="{uq}" uuid="C{tid:03d}{fid:04d}'+"0"*24+f'" type="{3 if fk else 7}">{ref(tid,fid,f,name)}</index>')
x+=['  <base_extra>','    <journal_file journal_file_enabled="false"/>','  </base_extra>','</base>']
(ROOT/"Project/Sources/catalog.4DCatalog").write_text("\n".join(x)+"\n")
print(len(tables),"tables",rel,"relations")
