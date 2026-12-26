// External information. Every record keeps its source URL and retrieval time.
// Feeds enrich the database; no business rule depends on a service being reachable.
property timeout : Integer

singleton Class constructor()
	This.timeout:=25

Function fetch($url : Text) : Object
	var $headers : Object:=New object("User-Agent"; "4D-desktop-demo/1.0")
	var $request : 4D.HTTPRequest
	Try
		$request:=4D.HTTPRequest.new($url; {method: "GET"; dataType: "text"; timeout: This.timeout; headers: $headers}).wait(This.timeout+5)
		If ($request.response=Null)
			return {success: False; message: "No response from "+$url}
		End if
		If ($request.response.status#200)
			return {success: False; message: "HTTP "+String($request.response.status)+" from "+Split string($url; "?")[0]}
		End if
		var $body : Variant:=This.parse(String($request.response.body))
		If (Value type($body)#Is object)
			return {success: False; message: "Unexpected response format."}
		End if
		return {success: True; body: $body}
	Catch
		return {success: False; message: "Request failed: "+Last errors[0].message}
	End try

// JSON Parse would turn "…T00:30:00Z" stamps into dates and lose the time, so they are kept as text.
Function parse($json : Text) : Variant
	return JSON Parse(Replace string($json; "Z\""; " Z\""))

Function stamp() : Text
	return Timestamp

// Elexon market index: £/MWh per half-hour settlement period; the zero-volume provider is ignored.
Function parseMarket($body : Object) : Collection
	var $out : Collection:=[]
	If (Value type($body.data)#Is collection)
		return $out
	End if
	var $r : Object
	For each ($r; $body.data)
		If (String($r.dataProvider)="APXMIDP") && (Value type($r.price)=Is real)
			var $min : Integer:=cs.Clock.me.fromISO(This.isoText($r.startTime))
			If ($min>=0)
				$out.push({slotMin: $min; price: $r.price})
			End if
		End if
	End for each
	return $out.orderBy("slotMin asc")

Function isoText($value : Variant) : Text
	return (Value type($value)=Is text) ? $value : ""

Function parseCarbon($body : Object) : Collection
	var $out : Collection:=[]
	If (Value type($body.data)#Is object) || (Value type($body.data.data)#Is collection)
		return $out
	End if
	var $r : Object
	For each ($r; $body.data.data)
		var $min : Integer:=cs.Clock.me.fromISO(This.isoText($r.from))
		If ($min>=0) && ($r.intensity#Null) && (Value type($r.intensity.forecast)=Is real)
			$out.push({slotMin: $min; intensity: $r.intensity.forecast; level: String($r.intensity.index)})
		End if
	End for each
	return $out

Function parseWeather($body : Object) : Collection
	var $out : Collection:=[]
	If ($body.hourly=Null) || (Value type($body.hourly.time)#Is collection)
		return $out
	End if
	var $i : Integer
	For ($i; 0; $body.hourly.time.length-1)
		var $min : Integer:=cs.Clock.me.fromISO(This.isoText($body.hourly.time[$i]))
		If ($min>=0) && ($body.hourly.wind_gusts_10m[$i]#Null)
			$out.push({hourMin: $min; tempC: Num($body.hourly.temperature_2m[$i]); gustKmh: Num($body.hourly.wind_gusts_10m[$i]); rainPct: Num($body.hourly.precipitation_probability[$i])})
		End if
	End for
	return $out

// Public chargers mapped by OpenStreetMap contributors: points, or the centre of a mapped area.
Function parseChargers($body : Object) : Collection
	var $out : Collection:=[]
	If (Value type($body.elements)#Is collection)
		return $out
	End if
	var $e : Object
	For each ($e; $body.elements)
		var $at : Object:=($e.center=Null) ? $e : $e.center
		If (Value type($at.lat)=Is real) && (Value type($at.lon)=Is real)
			var $tags : Object:=($e.tags=Null) ? {} : $e.tags
			$out.push({osmRef: String($e.type)+"/"+String($e.id); name: Substring(($tags.name=Null) ? "" : String($tags.name); 1; 80); operator: Substring(($tags.operator=Null) ? "" : String($tags.operator); 1; 80); lat: $at.lat; lon: $at.lon})
		End if
	End for each
	return $out

Function refreshMarket($now : Integer) : Object
	var $url : Text:="https://data.elexon.co.uk/bmrs/api/v1/balancing/pricing/market-index?from="+cs.Clock.me.utcISO($now-(2*1440))+"&to="+cs.Clock.me.utcISO($now)+"&format=json"
	return This._refresh(ds.MarketPrice; $url; Formula(cs.Feeds.me.parseMarket($1)))

Function refreshCarbon($now : Integer) : Object
	return This._refresh(ds.CarbonSlot; "https://api.carbonintensity.org.uk/regional/intensity/"+cs.Clock.me.utcISO($now)+"/fw48h/regionid/11"; Formula(cs.Feeds.me.parseCarbon($1)))

Function refreshWeather() : Object
	return This._refresh(ds.WeatherHour; "https://api.open-meteo.com/v1/forecast?latitude=50.45&longitude=-4.5&hourly=temperature_2m,wind_gusts_10m,precipitation_probability&forecast_days=3&timezone=Europe/London"; Formula(cs.Feeds.me.parseWeather($1)))

Function refreshChargers() : Object
	return This._refresh(ds.PublicCharger; "https://overpass-api.de/api/interpreter?data=%5Bout%3Ajson%5D%5Btimeout%3A50%5D%3Bnwr%5Bamenity%3Dcharging_station%5D%2849.93%2C-5.78%2C51.27%2C-2.95%29%3Bout%20center%20tags%3B"; Formula(cs.Feeds.me.parseChargers($1)))

Function _refresh($dataclass : 4D.DataClass; $url : Text; $parser : 4D.Function) : Object
	var $r : Object:=This.fetch($url)
	If (Not($r.success))
		return $r
	End if
	var $rows : Collection:=$parser.call(Null; $r.body)
	If ($rows.length=0)
		return {success: False; message: "The response held no usable rows."}
	End if
	return This._store($dataclass; $rows; $url)

// Replaces the cache for one dataset atomically, so a failure keeps the previous data.
Function _store($dataclass : 4D.DataClass; $rows : Collection; $url : Text) : Object
	return cs.Db.me.atomic(Formula(cs.Feeds.me._replace($dataclass; $rows; $url)))

Function _replace($dataclass : 4D.DataClass; $rows : Collection; $url : Text) : Object
	If ($dataclass.all().drop().length>0)
		throw(1502; "Another session is using the stored copy; it is kept. Try again shortly.")
	End if
	var $row : Object
	var $when : Text:=This.stamp()
	For each ($row; $rows)
		If ($row=Null)
			throw(1501; "The service returned an empty row; the stored copy is kept.")
		End if
		var $entity : 4D.Entity:=$dataclass.new()
		$entity.fromObject($row)
		$entity.source:=Substring($url; 1; 200)
		$entity.retrievedAt:=$when
		cs.Db.me.save($entity)
	End for each
	return {count: $rows.length}
