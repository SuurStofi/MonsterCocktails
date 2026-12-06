# test_case.gd
# Base class for tests. Methods named test_* are run by tests/run_tests.gd; they may await.
class_name TestCase
extends Node

var failures: Array[String] = []
var current_test := ""

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append("%s: %s" % [current_test, message])

func check_eq(actual, expected, message: String = "") -> void:
	if actual != expected:
		failures.append("%s: %s expected %s, got %s" % [current_test, message, str(expected), str(actual)])

## Waits for n physics frames.
func frames(n: int = 1) -> void:
	for i in n:
		await get_tree().physics_frame

## Optional per-test setup and cleanup.
func before_each() -> void:
	pass

func after_each() -> void:
	pass
