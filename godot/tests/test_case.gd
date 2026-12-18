class_name TestCase
extends RefCounted
## Base of the tests run by tests/runner.gd. A test file extends
## TestCase; every method named test_* is a test. Failed checks are
## collected, a test passes when it records none.

var failures: PackedStringArray = PackedStringArray()
var _current: String = ""


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func check(cond: bool, what: String = "") -> bool:
	if not cond:
		failures.append("%s: %s" % [_current, what if what != "" else "check failed"])
	return cond


func eq(got: Variant, want: Variant, what: String = "") -> bool:
	var same: bool = typeof(got) == typeof(want) and got == want
	if not same and (got is float or got is int) and (want is float or want is int):
		same = is_equal_approx(float(got), float(want))
	if not same:
		failures.append("%s: %sgot %s, want %s" % [_current, what + ": " if what != "" else "", var_to_str(got), var_to_str(want)])
	return same


func begin(name: String) -> void:
	_current = name
