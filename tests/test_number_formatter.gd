@tool
extends McpTestSuite

var _saved_style: NumberFormatter.Style


func suite_name() -> String:
	return "number_formatter"


func setup() -> void :
	_saved_style = NumberFormatter.style
	NumberFormatter.style = NumberFormatter.Style.SUFFIX


func teardown() -> void :
	NumberFormatter.style = _saved_style


func test_small_numbers() -> void :
	assert_eq(NumberFormatter.format(0.0), "0")
	assert_eq(NumberFormatter.format(7.0), "7")
	assert_eq(NumberFormatter.format(2.5), "2.50")
	assert_eq(NumberFormatter.format(42.27), "42.3")
	assert_eq(NumberFormatter.format(999.0), "999")


func test_suffix_boundaries() -> void :
	assert_eq(NumberFormatter.format(1000.0), "1.00K")
	assert_eq(NumberFormatter.format(1234.0), "1.23K")
	assert_eq(NumberFormatter.format(45600000.0), "45.6M")
	assert_eq(NumberFormatter.format(999999.0), "1.00M", "rounding carries into the next suffix")
	assert_eq(NumberFormatter.format(7890000000.0), "7.89B")


func test_scientific_after_last_suffix() -> void :
	assert_eq(NumberFormatter.format(1.2300000000000001e+36), "1.23e36")


func test_negative_and_special() -> void :
	assert_eq(NumberFormatter.format(-1234.0), "-1.23K")
	assert_eq(NumberFormatter.format(INF), "∞")


func test_scientific_style() -> void :
	NumberFormatter.style = NumberFormatter.Style.SCIENTIFIC
	assert_eq(NumberFormatter.format(12345.0), "1.23e4")


func test_engineering_style() -> void :
	NumberFormatter.style = NumberFormatter.Style.ENGINEERING
	assert_eq(NumberFormatter.format(12345.0), "12.3e3")


func test_rate_and_duration() -> void :
	assert_eq(NumberFormatter.format_rate(1234.0), "+1.23K/s")
	assert_eq(NumberFormatter.format_duration(7980.0), "2h 13m")
	assert_eq(NumberFormatter.format_duration(45.0), "45s")
