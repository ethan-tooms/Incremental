extends RefCounted
## Minimal test base. Methods starting with `test_` are run by tests/run_tests.gd.

var failures: Array[String] = []


func assert_eq(actual: Variant, expected: Variant, label := "") -> void:
	if actual != expected:
		failures.append("%s expected <%s> got <%s>" % [label, str(expected), str(actual)])


func assert_true(value: bool, label := "") -> void:
	if not value:
		failures.append("%s expected true" % label)
