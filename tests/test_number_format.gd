extends "res://tests/test_case.gd"


func test_small_numbers() -> void:
	assert_eq(NumberFormat.format(0), "0")
	assert_eq(NumberFormat.format(7), "7")
	assert_eq(NumberFormat.format(2.5), "2.5")
	assert_eq(NumberFormat.format(950), "950")
	assert_eq(NumberFormat.format(999.9), "999")


func test_suffixes() -> void:
	assert_eq(NumberFormat.format(1000), "1.00K")
	assert_eq(NumberFormat.format(12345), "12.3K")
	assert_eq(NumberFormat.format(123456), "123K")
	assert_eq(NumberFormat.format(4.2e9), "4.20B")


func test_rounding_carry() -> void:
	assert_eq(NumberFormat.format(999999), "1.00M")
	assert_eq(NumberFormat.format(9996), "10.0K")
	assert_eq(NumberFormat.format(99960), "100K")
	assert_eq(NumberFormat.format(999400), "999K")


func test_scientific_fallback() -> void:
	assert_eq(NumberFormat.format(1e36), "1.00e36")


func test_negative_and_infinite() -> void:
	assert_eq(NumberFormat.format(-12345), "-12.3K")
	assert_eq(NumberFormat.format(INF), "∞")
