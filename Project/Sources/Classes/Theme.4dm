// Every screen colour comes from here. Printed documents have their own fixed palette.
singleton Class constructor()

Function names() : Collection
	return ["Tideline"; "Moorland"; "Harbour night"]

Function accents() : Collection
	return ["Theme"; "Violet"; "Teal"; "Rust"; "Blue"]

Function isDark($appearance : Text; $system : Text) : Boolean
	return ($appearance="Dark") || (($appearance="System") && ($system="dark"))

Function tokens($theme : Text; $accent : Text; $dark : Boolean) : Object
	var $base : Object
	Case of
		: ($theme="Moorland")
			$base:={rail: "#2C2A1E"; accent: "#8A6A1F"; accentDark: "#D8B45A"; sea: "#D9DDD2"; land: "#F7F3E8"; seaDark: "#15170F"; landDark: "#25281C"}
		: ($theme="Harbour night")
			$base:={rail: "#0B2233"; accent: "#0C6E86"; accentDark: "#4CC0D9"; sea: "#C9DAE3"; land: "#F3F6F5"; seaDark: "#081722"; landDark: "#142A39"}
		Else
			$base:={rail: "#231B45"; accent: "#5A46C8"; accentDark: "#A594FF"; sea: "#D3DEE9"; land: "#FAF8F3"; seaDark: "#110F20"; landDark: "#232038"}
	End case
	var $picks : Object:={Violet: ["#5A46C8"; "#A594FF"]; Teal: ["#0C7A6B"; "#4FCDB9"]; Rust: ["#B4491F"; "#F08C5F"]; Blue: ["#1F62B8"; "#77B0FA"]}
	var $t : Object:={dark: $dark; rail: $base.rail; railText: "#FFFFFF"; railMuted: "#B9B4D0"}
	If ($picks[$accent]=Null)
		$t.accent:=$dark ? $base.accentDark : $base.accent
	Else
		$t.accent:=$picks[$accent][($dark ? 1 : 0)]
	End if
	If ($dark)
		$t.page:="#16151D"
		$t.card:="#201F2A"
		$t.alt:="#272633"
		$t.ink:="#ECEBF3"
		$t.muted:="#A3A0B5"
		$t.line:="#3A3849"
		$t.sea:=$base.seaDark
		$t.land:=$base.landDark
		$t.coast:="#4C4A66"
		$t.road:="#5A5470"
		$t.good:="#46C08A"
		$t.busy:="#7C9BFF"
		$t.warn:="#E9A63C"
		$t.bad:="#F0705F"
		$t.off:="#8A879C"
		$t.onMark:="#14131B"
	Else
		$t.page:="#EFEEF4"
		$t.card:="#FFFFFF"
		$t.alt:="#F6F5FA"
		$t.ink:="#211E33"
		$t.muted:="#625E78"
		$t.line:="#D9D6E4"
		$t.sea:=$base.sea
		$t.land:=$base.land
		$t.coast:="#9FB0C2"
		$t.road:="#DCCFB4"
		$t.good:="#1F8A5B"
		$t.busy:="#3D63D8"
		$t.warn:="#B56A00"
		$t.bad:="#C63A2B"
		$t.off:="#77738C"
		$t.onMark:="#FFFFFF"
	End if
	return $t

// Printed charts use ink on paper whatever the screen looks like.
Function paper() : Object
	return This.tokens("Tideline"; "Violet"; False)
