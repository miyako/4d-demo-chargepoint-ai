// Per-row typography and column widths of the shared document row form.
#DECLARE($form : Text)
var $head : Boolean:=(Form.kind="th")
var $total : Boolean:=(Form.kind="total")
OBJECT SET VISIBLE(*; "shade"; $head)
OBJECT SET VISIBLE(*; "flag"; Form.kind="flag")
OBJECT SET VISIBLE(*; "rule"; $total)
OBJECT SET FONT STYLE(*; "c@"; ($head || $total) ? Bold : Plain)
var $x : Integer:=0
var $i : Integer
For ($i; 1; 5)
	var $w : Integer:=(Form.kind="note") ? (($i=1) ? 555 : 0) : Form.cols[($i-1)]
	OBJECT SET VISIBLE(*; "c"+String($i); $w>0)
	If ($w>0)
		OBJECT SET COORDINATES(*; "c"+String($i); $x+4; 2; ($x+$w)-4; 15)
		// The last column holds amounts.
		OBJECT SET HORIZONTAL ALIGNMENT(*; "c"+String($i); (($i=5) && (Form.kind#"note")) ? Align right : Align left)
	End if
	$x+=$w
End for
