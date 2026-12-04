class_name NumberFormat
## Formats numbers for display: 950 -> "950", 12345 -> "12.3K", 4.2e9 -> "4.20B".
## Past the suffix list it falls back to scientific notation ("1.00e36").

const SUFFIXES := ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]


static func format(n: float) -> String:
	if is_nan(n):
		return "NaN"
	if is_inf(n):
		return "∞" if n > 0 else "-∞"
	if n < 0:
		return "-" + format(-n)
	if n < 1000:
		if n == floorf(n):
			return str(int(n))
		return ("%.1f" % n) if n < 10 else str(int(floorf(n)))

	var exponent := _exponent10(n)
	var tier := exponent / 3
	if tier >= SUFFIXES.size():
		return "%.2fe%d" % [n / pow(10.0, exponent), exponent]

	var scaled := n / pow(1000.0, tier)
	# 3 significant digits: 1.23K, 12.3K, 123K.
	var digits := 0 if scaled >= 100 else (1 if scaled >= 10 else 2)
	var rounded := snappedf(scaled, pow(10.0, -digits))
	if digits > 0 and rounded >= pow(10.0, 3 - digits):
		# Rounding gained a digit (9.996 -> 10.00): drop a decimal to stay at 3 digits.
		digits -= 1
		rounded = snappedf(scaled, pow(10.0, -digits))
	if rounded >= 1000.0:
		# Rounding pushed 999.95K up to 1000K: show 1.00M instead.
		tier += 1
		if tier >= SUFFIXES.size():
			return "%.2fe%d" % [1.0, tier * 3]
		rounded = 1.0
		digits = 2
	return ("%." + str(digits) + "f") % rounded + SUFFIXES[tier]


## floor(log10(n)) for n >= 1, corrected for floating-point error
## (log(1000) / log(10) is 2.9999999999999996, not 3). Also rounds the mantissa,
## so 9.996e35 counts as 1.00e36.
static func _exponent10(n: float) -> int:
	var e := int(floor(log(n) / log(10.0)))
	if n / pow(10.0, e + 1) >= 0.9995:
		e += 1
	elif n / pow(10.0, e) < 1.0:
		e -= 1
	return e


## Formats a length of time: 45 -> "45s", 754 -> "12m 34s", 8040 -> "2h 14m", 190000 -> "2d 4h".
static func duration(seconds: float) -> String:
	var s := int(maxf(seconds, 0.0))
	if s < 60:
		return "%ds" % s
	if s < 3600:
		return "%dm %02ds" % [s / 60, s % 60]
	if s < 86400:
		return "%dh %02dm" % [s / 3600, (s % 3600) / 60]
	return "%dd %dh" % [s / 86400, (s % 86400) / 3600]
